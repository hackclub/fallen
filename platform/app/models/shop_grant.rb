# The HCB card grant a shop order is paid out as, for items with a grant amount (ShopItem#grant_cents, like an eSIM
# grant). Made when the order is placed; with the shop_auto_grants flag on, ShopGrantJob sends it at once and marks the
# order sent, otherwise the order waits in the staff queue and is fulfilled by hand. A person's first order of an item
# makes a card grant and later orders of that item top it up (a new card once HCB has closed it or it is about to
# expire), kept apart from their design funding card.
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
#  index_shop_grants_on_hcb_id         (hcb_id)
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
  scope :sent, -> { where(status: "sent") }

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
    purpose = "Fallen: #{item.name}".truncate(HcbGrantCard::PURPOSE_MAX_LENGTH)
    # Recorded before HCB is called, so a lost reply is settled against this card (check_hcb!).
    update_columns(hcb_id: top_up_card_id)
    if hcb_id
      Hcb.topup_card_grant(hcb_id, amount_cents:)
      relabel_card(item, purpose)
      landed!(hcb_id)
    else
      instructions = instructions_for(item, amount_cents)
      data = Hcb.create_card_grant(amount_cents:, email: user.email, purpose:, instructions:, invite_message: instructions)
      landed!(data[:id])
    end
  rescue GrantLedger::Mismatch => e
    update!(status: "failed", error: e.message)
    Sentry.capture_message("HCB and Fallen disagree on a person's grants", level: :warning, extra: { order: shop_order.public_id, error: e.message })
  rescue Hcb::Error, KeyError => e
    update!(status: "pending", hcb_id: nil, error: e.message)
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
      landed!(hcb_id || unclaimed_grant_id)
    elsif extra.zero?
      update!(status: "pending", hcb_id: nil, error: nil)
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
    topped_up = ShopGrant.sent.where(hcb_id:).where.not(id:).exists?
    update!(status: "sent", hcb_id:, sent_at: Time.current, error: nil)
    note = if topped_up
      "Added #{Money.format(amount_cents)} to the HCB card grant #{user.email} already has for this (now #{Money.format(card_total(hcb_id))})."
    else
      "Sent as an HCB card grant of #{Money.format(amount_cents)} to #{user.email}. Check that inbox for HCB's invite."
    end
    shop_order.mark_sent!(by: nil, note:)
    GrantLedgerSyncJob.perform_later
  end

  def instructions_for(item, total_cents)
    "#{HcbGrantCard.markdown_text(item.name)} from the Fallen shop, #{Money.format(total_cents)}.\n\n#{HcbGrantCard.markdown_text(item.description)}".strip
  end

  def card_total(hcb_id) = ShopGrant.sent.where(hcb_id:).sum(:amount_cents)

  # The card the person's last order of this item went to, unless HCB has closed it or it is about to expire; then a
  # new one is made. Read after GrantLedger.check! has synced HCB's copy.
  def top_up_card_id
    id = ShopGrant.sent.where(user:).where.not(hcb_id: nil).joins(:shop_order)
      .where(shop_orders: { shop_item_id: shop_order.shop_item_id }).order(sent_at: :desc).pick(:hcb_id)
    return id if id.nil? || !Hcb.writes_allowed?

    copy = HcbOrgGrant.find_by(hcb_id: id)
    id if copy&.status == "active" && !copy.expires_soon?
  end

  # The card's instructions say what's on it. The money has already moved, so a failure here is only reported.
  def relabel_card(item, purpose)
    Hcb.update_card_grant(hcb_id, purpose:, instructions: instructions_for(item, card_total(hcb_id) + amount_cents))
  rescue StandardError => e
    Sentry.capture_exception(e, extra: { card: hcb_id })
  end

  # A create that reached HCB but never got back to Fallen: the newest grant to this person nothing in Fallen points at.
  def unclaimed_grant_id
    HcbOrgGrant.counted.where(user:).where.not(hcb_id: HcbGrantCard.select(:hcb_id)).where.not(hcb_id: ShopGrant.where.not(hcb_id: nil).select(:hcb_id))
      .order(:id).last&.hcb_id
  end
end
