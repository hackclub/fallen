require "test_helper"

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
class ShopGrantTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @user = users(:member)
    @user.xp_entries.create!(kind: "transfer", amount: ShopBalance::QUALIFYING_XP + 100, day: Date.current)
    @user.reload
  end

  test "buying a grant item makes a grant for each one bought and queues it" do
    order = nil
    assert_enqueued_with(job: ShopGrantJob) { order = ShopOrder.place!(user: @user, item: shop_items(:esim), quantity: 3) }
    assert_equal [ 3000, "pending" ], [ order.shop_grant.amount_cents, order.shop_grant.status ]
    assert_nil ShopOrder.place!(user: @user, item: shop_items(:sticker), quantity: 1).shop_grant
  end

  test "sending makes its own card grant, marks the order sent and tells the buyer" do
    order = ShopOrder.place!(user: @user, item: shop_items(:esim), quantity: 2)
    with_fake_hcb do |hcb|
      assert_enqueued_with(job: ShopOrderNotifyJob, args: [ order, "sent" ]) { order.shop_grant.send! }
      grant = order.shop_grant.reload
      assert_equal [ "sent", "cdg_1" ], [ grant.status, grant.hcb_id ]
      assert_equal 2000, hcb[:grants].first[:amount_cents]
      assert_equal "Fallen: $10 eSIM grant", hcb[:grants].first[:purpose]
      assert order.reload.sent?
      assert_match "HCB card grant of $20 ", order.staff_note

      GrantLedger.sync!
      assert_equal @user.id, HcbOrgGrant.find_by(hcb_id: "cdg_1").user_id
      assert_equal GrantLedger.paid_cents(@user), GrantLedger.sent_cents(@user), "the ledger counts it, so design funding still sends"
      assert_empty GrantLedger.mismatches(Time.current)
    end
  end

  test "later orders of the item top up the same card instead of making another" do
    first, second, third = Array.new(3) { ShopOrder.place!(user: @user, item: shop_items(:esim), quantity: it + 1) }
    with_fake_hcb do |hcb|
      [ first, second, third ].each { it.shop_grant.send! }
      assert_equal [ [ "cdg_1", 6000 ] ], hcb[:grants].map { [ it[:id], it[:amount_cents] ] }
      assert_equal [ "cdg_1" ] * 3, [ first, second, third ].map { it.shop_grant.reload.hcb_id }
      assert third.reload.sent?
      assert_match "now $60", third.staff_note
      assert_match "$60", hcb[:grants].first[:instructions]

      GrantLedger.sync!
      assert_equal 6000, GrantLedger.paid_cents(@user)
      assert_equal GrantLedger.paid_cents(@user), GrantLedger.sent_cents(@user)
    end
  end

  test "a card HCB has closed or that is about to expire gets a new one" do
    first, second, third = Array.new(3) { ShopOrder.place!(user: @user, item: shop_items(:esim), quantity: 1) }
    with_fake_hcb do |hcb|
      first.shop_grant.send!
      hcb[:grants].first[:expires_on] = Date.tomorrow.iso8601
      second.shop_grant.send!
      hcb[:grants].last[:status] = "canceled"
      third.shop_grant.send!
      assert_equal %w[cdg_1 cdg_2 cdg_3], [ first, second, third ].map { it.shop_grant.reload.hcb_id }
      assert_equal [ 1000 ] * 3, hcb[:grants].pluck(:amount_cents)
    end
  end

  test "a top-up whose reply is lost is settled against that card, not sent again" do
    first, second = Array.new(2) { ShopOrder.place!(user: @user, item: shop_items(:esim), quantity: 1) }
    with_fake_hcb do |hcb|
      first.shop_grant.send!
      hcb[:lose_reply] = true
      second.shop_grant.send!
      grant = second.shop_grant.reload
      assert_equal [ "failed", "cdg_1" ], [ grant.status, grant.hcb_id ]

      ShopGrantJob.perform_now(grant, by_hand: true)
      assert_equal [ "sent", "cdg_1" ], [ grant.reload.status, grant.hcb_id ]
      assert_equal [ 2000 ], hcb[:grants].pluck(:amount_cents)
      assert second.reload.sent?
    end
  end

  test "design funding after a shop grant still passes the ledger and tops up its own card, not the eSIM one" do
    order = ShopOrder.place!(user: @user, item: shop_items(:esim), quantity: 1)
    submission = submit_design(projects(:station))
    submission.update!(status: "approved", approved_cents: 700)
    payout = GrantPayout.create!(submission:, user: submission.user, amount_cents: 700)
    with_fake_hcb do |hcb|
      order.shop_grant.send!
      payout.send!
      assert payout.reload.sent?, payout.error
      assert_equal [ 1000, 700 ], hcb[:grants].pluck(:amount_cents)
    end
  end

  test "a cancelled order's grant is never sent, and a sent grant's order can't be cancelled" do
    order = ShopOrder.place!(user: @user, item: shop_items(:esim), quantity: 1)
    order.cancel!(by: users(:admin))
    with_fake_hcb do |hcb|
      order.shop_grant.reload.send!
      assert order.shop_grant.skipped?
      assert_empty hcb[:grants]

      sent = ShopOrder.place!(user: @user, item: shop_items(:esim), quantity: 1)
      sent.shop_grant.send!
      assert_raises(ShopOrder::Refused, match: /HCB grant/) { sent.reload.cancel!(by: users(:admin)) }
      assert_raises(ShopOrder::Refused, match: /HCB grant/) { sent.reopen!(by: users(:admin)) }
      assert sent.reload.sent?
    end
  end

  test "staff marking it sent by hand means it's never sent from here" do
    order = ShopOrder.place!(user: @user, item: shop_items(:esim), quantity: 1)
    order.mark_sent!(by: users(:admin))
    assert order.shop_grant.reload.skipped?
  end

  test "a reply lost on the way back is settled from HCB's numbers, not sent twice" do
    order = ShopOrder.place!(user: @user, item: shop_items(:esim), quantity: 1)
    with_fake_hcb do |hcb|
      hcb[:lose_reply] = true
      order.shop_grant.send!
      grant = order.shop_grant.reload
      assert grant.failed?
      assert order.reload.pending?
      assert_raises(ShopOrder::Refused) { order.cancel!(by: users(:admin)) }

      ShopGrantJob.perform_now(grant, by_hand: true)
      assert_equal [ "sent", "cdg_1" ], [ grant.reload.status, grant.hcb_id ]
      assert_equal 1, hcb[:grants].size
      assert order.reload.sent?
    end
  end

  test "it waits for staff unless automatic shop grants are on" do
    order = ShopOrder.place!(user: @user, item: shop_items(:esim), quantity: 1)
    with_fake_hcb do |hcb|
      ShopGrantJob.perform_now(order.shop_grant)
      assert order.shop_grant.reload.pending?
      assert_empty hcb[:grants]
    end
  end

  test "the sweep sends waiting grants only when automatic sending is on" do
    order = ShopOrder.place!(user: @user, item: shop_items(:esim), quantity: 1)
    assert_no_enqueued_jobs(only: ShopGrantJob) { ShopGrantSweepJob.perform_now }

    original = ShopGrant.method(:automatic?)
    ShopGrant.define_singleton_method(:automatic?) { true }
    assert_enqueued_with(job: ShopGrantJob, args: [ order.shop_grant ]) { ShopGrantSweepJob.perform_now }
  ensure
    ShopGrant.define_singleton_method(:automatic?, original)
  end
end
