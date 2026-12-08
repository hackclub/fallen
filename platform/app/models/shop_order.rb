# Something bought in the shop (ShopItem), paid from the balance (ShopBalance). Pending until staff send it; staff can
# cancel it (the buyer can ask them to), and event items are dropped for people who didn't qualify. Cancelled and
# dropped orders cost nothing and give their stock back. The price is kept as it was when bought.
#
# The address is copied from Hack Club Auth when a posted item is bought (ShopOrderAddressJob), so staff can send it
# without asking again. An order for an item with options (ShopItem#options?) keeps which ones, one per unit.
# An item with a grant amount (ShopItem#grant_cents) is paid out as an HCB card grant (ShopGrant); once that money
# may have left HCB the order can't be cancelled or reopened.
# == Schema Information
#
# Table name: shop_orders
#
#  id                   :bigint           not null, primary key
#  address              :text
#  address_error        :string
#  cancel_reason        :text
#  cancel_requested_at  :datetime
#  category             :string           not null
#  closed_at            :datetime
#  flights_confirmed_at :datetime
#  options              :string           default([]), not null, is an Array
#  quantity             :integer          default(1), not null
#  sent_at              :datetime
#  staff_note           :text
#  status               :string           default("pending"), not null
#  total                :integer          not null
#  unit_price           :integer          not null
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  closed_by_id         :bigint
#  sent_by_id           :bigint
#  shop_item_id         :bigint           not null
#  user_id              :bigint           not null
#
# Indexes
#
#  index_shop_orders_on_cancel_requested_at    (cancel_requested_at)
#  index_shop_orders_on_closed_by_id           (closed_by_id)
#  index_shop_orders_on_sent_by_id             (sent_by_id)
#  index_shop_orders_on_shop_item_id           (shop_item_id)
#  index_shop_orders_on_status_and_created_at  (status,created_at)
#  index_shop_orders_on_user_id                (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (closed_by_id => users.id)
#  fk_rails_...  (sent_by_id => users.id)
#  fk_rails_...  (shop_item_id => shop_items.id)
#  fk_rails_...  (user_id => users.id)
#
class ShopOrder < ApplicationRecord
  include PublicIdentifiable

  set_public_id_prefix :ord
  has_paper_trail skip: %i[address]

  STATUSES = %w[pending sent cancelled dropped].freeze
  COUNTED = %w[pending sent].freeze
  MAX_QUANTITY = 20

  class Refused < StandardError; end

  encrypts :address

  belongs_to :user
  belongs_to :shop_item
  belongs_to :sent_by, class_name: "User", optional: true
  belongs_to :closed_by, class_name: "User", optional: true
  has_one :shop_grant, dependent: :restrict_with_error

  validates :status, inclusion: { in: STATUSES }
  validates :category, inclusion: { in: ShopItem::CATEGORIES }
  validates :quantity, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: MAX_QUANTITY }
  validates :cancel_reason, :staff_note, length: { maximum: 2000 }

  scope :counted, -> { where(status: COUNTED) }
  scope :newest_first, -> { order(created_at: :desc, id: :desc) }
  scope :oldest_first, -> { order(:created_at, :id) }

  STATUSES.each { |status| define_method(:"#{status}?") { self.status == status } }
  def event? = category == "event"
  def cancel_requested? = cancel_requested_at.present? && pending?
  def address_data = address.present? ? JSON.parse(address) : nil

  # Buys `quantity` of `item` for `user`, or raises Refused saying why. The item's row lock serialises stock and the
  # user's serialises their balance, so two tabs can't spend the same XP.
  def self.place!(user:, item:, quantity:, flights: false, options: [])
    quantity = quantity.to_i
    order = transaction do
      item.lock!
      user.lock!
      raise Refused, "This isn't in the shop any more" if item.discarded?
      if item.options?
        options = pick_options(user:, item:, options:)
        quantity = options.size
      else
        options = []
      end
      raise Refused, "Pick how many" unless quantity.between?(1, MAX_QUANTITY)
      raise Refused, item.sold_out? ? "Sold out" : "Only #{item.stock} left" if item.stock && item.stock < quantity
      if item.per_person_limit
        had = user.shop_orders.counted.where(shop_item: item).sum(:quantity)
        raise Refused, "You can get at most #{item.per_person_limit} of these, and you've ordered #{had}" if had + quantity > item.per_person_limit
      end
      if (refusal = ShopBalance.new(user).refusal(item, quantity, flights:))
        raise Refused, refusal
      end

      item.update!(stock: item.stock - quantity) if item.stock
      order = create!(user:, shop_item: item, quantity:, options:, unit_price: item.price, total: item.price * quantity, category: item.category,
        flights_confirmed_at: (Time.current if item.event?))
      order.create_shop_grant!(user:, amount_cents: item.grant_cents * quantity) if item.grant_cents
      order
    end
    ShopOrderAddressJob.perform_later(order) if item.ships?
    ShopGrantJob.perform_later(order.shop_grant) if order.shop_grant
    order
  end

  def request_cancel!(reason)
    raise Refused, "Only orders that haven't been sent can be cancelled" unless pending?
    raise Refused, "Say why, so staff can decide" if reason.blank?

    update!(cancel_requested_at: Time.current, cancel_reason: reason.to_s.strip)
  end

  def decline_cancel!(by:)
    update!(cancel_requested_at: nil)
    notify(:cancel_declined)
  end

  def mark_sent!(by:, note: nil)
    shop_grant&.skip!
    change_status!("sent", sent_at: Time.current, sent_by: by, cancel_requested_at: nil, staff_note: note.presence || staff_note)
    notify(:sent)
  end

  def reopen!(by:)
    refuse_if_granted!
    change_status!("pending", sent_at: nil, sent_by: nil)
  end

  def cancel!(by:)
    close!("cancelled", by:)
    notify(:cancelled)
  end

  def drop!(by:)
    close!("dropped", by:)
    notify(:dropped)
  end

  # After the deadline: event orders of everyone who didn't reach the final stage, so they're charged nothing.
  def self.drop_unqualified!(by:)
    raise Refused, "Wait until the deadline has passed" if Time.current <= DailyGoal::DEADLINE

    where(category: "event", status: "pending").includes(:user).find_each.count do |order|
      next false if order.user.stage == Evolution::FINAL_STAGE

      order.drop!(by:)
      true
    rescue Refused
      false
    end
  end

  # The options asked for, in the item's order, checked against the ones the user already has.
  def self.pick_options(user:, item:, options:)
    options = Array(options).map(&:to_s)
    raise Refused, "Pick from the options listed" unless (options - item.options).empty?

    options = item.options & options
    raise Refused, "Pick one" if options.empty?

    had = user.shop_orders.counted.where(shop_item: item).pluck(:options).flatten & options
    raise Refused, "You already have #{had.to_sentence}" if had.any?

    options
  end
  private_class_method :pick_options

  private

  def change_status!(status, **attributes)
    with_lock do
      raise Refused, "This order is #{self.status}" if closed?

      update!(status:, **attributes)
    end
  end

  def close!(status, by:)
    transaction do
      shop_item.lock!
      lock! # ShopGrant#send! claims its grant under this lock, so the check below can't race a send.
      refuse_if_granted!
      shop_grant&.skip!
      change_status!(status, closed_at: Time.current, closed_by: by, cancel_requested_at: nil)
      shop_item.update!(stock: shop_item.stock + quantity) if shop_item.stock
    end
  end

  def closed? = cancelled? || dropped?

  def refuse_if_granted!
    raise Refused, "Its HCB grant has been sent (or may have been), so it stays" if shop_grant&.reload&.holds_order?
  end

  def notify(event) = ShopOrderNotifyJob.perform_later(self, event.to_s)
end
