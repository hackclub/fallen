# The HCB card grant a shop order is paid out as, for items with a grant amount (ShopItem#grant_cents, like an eSIM
# grant). Made when the order is placed; with the shop_auto_grants flag on, ShopGrantJob sends it at once and marks the
# order sent, otherwise the order waits in the staff queue and is fulfilled by hand. Each order gets its own card grant,
# kept apart from the person's design funding card.
#
# Sending works like GrantPayout#send!: at most once, checked against GrantLedger first (which counts these alongside
# design funding), and a failed send is settled from HCB's numbers by check_hcb!.
# == Schema Information
#
# Table name: shop_grants
#
#  id            :bigint           not null, primary key
#  amount_cents  :integer          not null
#  error         :text
#  sent_at       :datetime
#  status        :string           default("pending"), not null
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  hcb_id        :string
#  shop_order_id :bigint           not null
#  user_id       :bigint           not null
#
# Indexes
#
#  index_shop_grants_on_hcb_id         (hcb_id) UNIQUE
#  index_shop_grants_on_shop_order_id  (shop_order_id) UNIQUE
#  index_shop_grants_on_status         (status)
#  index_shop_grants_on_user_id        (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (shop_order_id => shop_orders.id)
#  fk_rails_...  (user_id => users.id)
#
class ShopGrant < ApplicationRecord
  has_paper_trail

  STATUSES = %w[pending sending sent failed skipped].freeze
  FLAG = :shop_auto_grants

  belongs_to :shop_order
  belongs_to :user

  validates :status, inclusion: { in: STATUSES }
  validates :amount_cents, numericality: { only_integer: true, greater_than: 0 }

  STATUSES.each { |status| define_method(:"#{status}?") { self.status == status } }

  def self.automatic? = Flipper.enabled?(FLAG) && Hcb.configured? && HcbConnection.current&.connected?

  def send!
    claimed = shop_order.with_lock do
      unless shop_order.pending?
        skip!
        next false
      end

      ShopGrant.where(id:, status: "pending").update_all(status: "sending", error: nil, updated_at: Time.current) == 1
    end
    return unless claimed

    reload
    GrantLedger.check!(user)
    item = shop_order.shop_item
    instructions = instructions_for(item)
    data = Hcb.create_card_grant(amount_cents:, email: user.email, purpose: "Fallen: #{item.name}".truncate(HcbGrantCard::PURPOSE_MAX_LENGTH),
      instructions:, invite_message: instructions)
    landed!(data[:id])
  rescue GrantLedger::Mismatch => e
    update!(status: "failed", error: e.message)
    Sentry.capture_message("HCB and Fallen disagree on a person's grants", level: :warning, extra: { order: shop_order.public_id, error: e.message })
  rescue Hcb::Error, KeyError => e
    update!(status: "pending", error: e.message)
  rescue StandardError => e
    update!(status: "failed", error: "#{e.class}: #{e.message.truncate(500)}. It may have reached HCB; trying again checks first.")
    Sentry.capture_exception(e)
  end

  # Like GrantPayout#check_hcb!: HCB holding exactly this much more than Fallen has sent means it went through.
  def check_hcb!
    return unless failed? || (sending? && updated_at < GrantLedger::SENDING_GRACE.ago)

    GrantLedger.sync!
    extra = GrantLedger.paid_cents(user) - GrantLedger.sent_cents(user)
    if extra == amount_cents
      landed!(unclaimed_grant_id)
    elsif extra.zero?
      update!(status: "pending", error: nil)
    else
      update!(status: "failed", error: "HCB shows #{Money.format(extra)} more than Fallen has sent #{user.email}, which doesn't match " \
        "this #{Money.format(amount_cents)}. Sort it out on HCB, then mark the order sent or try again.")
    end
  rescue Hcb::Error => e
    update!(error: e.message)
  end

  # Staff fulfilled or closed the order themselves, so this is never sent and doesn't count.
  def skip!
    update!(status: "skipped") if pending?
  end

  # Money may have left (or be leaving) HCB, so the order can't be cancelled or reopened.
  def holds_order? = sending? || sent? || failed?

  private

  def landed!(hcb_id)
    update!(status: "sent", hcb_id:, sent_at: Time.current, error: nil)
    shop_order.mark_sent!(by: nil, note: "Sent as an HCB card grant of #{Money.format(amount_cents)} to #{user.email}. Check that inbox for HCB's invite.")
    GrantLedgerSyncJob.perform_later
  end

  def instructions_for(item)
    "#{HcbGrantCard.markdown_text(item.name)} from the Fallen shop, #{Money.format(amount_cents)}.\n\n#{HcbGrantCard.markdown_text(item.description)}".strip
  end

  # A create that reached HCB but never got back to Fallen: the newest grant to this person nothing in Fallen points at.
  def unclaimed_grant_id
    HcbOrgGrant.counted.where(user:).where.not(hcb_id: HcbGrantCard.select(:hcb_id)).where.not(hcb_id: ShopGrant.where.not(hcb_id: nil).select(:hcb_id))
      .order(:id).last&.hcb_id
  end
end
