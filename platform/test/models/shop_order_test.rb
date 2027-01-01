require "test_helper"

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
class ShopOrderTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @user = users(:member)
    @user.xp_entries.create!(kind: "transfer", amount: ShopBalance::QUALIFYING_XP + 100, day: Date.current) # the fixtures' 20 journal XP wait for review
    @user.reload
  end

  test "buying takes stock and keeps the price it was bought at" do
    shirt = shop_items(:shirt)
    order = ShopOrder.place!(user: @user, item: shirt, quantity: 2)

    assert_equal 1, shirt.reload.stock
    assert_equal 40, order.total
    assert_equal "general", order.category
    shirt.update!(price: 99)
    assert_equal 20, order.reload.unit_price
  end

  test "stock and the limit per person are kept" do
    shirt = shop_items(:shirt)
    assert_raises(ShopOrder::Refused, match: /at most 2/) { ShopOrder.place!(user: @user, item: shirt, quantity: 3) }
    ShopOrder.place!(user: @user, item: shirt, quantity: 2)
    error = assert_raises(ShopOrder::Refused) { ShopOrder.place!(user: @user, item: shirt, quantity: 1) }
    assert_match "at most 2", error.message

    shirt.update!(stock: 0, per_person_limit: nil)
    assert_raises(ShopOrder::Refused, match: /Sold out/) { ShopOrder.place!(user: @user, item: shirt, quantity: 1) }
  end

  test "general and travel items can't take the balance below zero" do
    assert_equal 100, ShopBalance.new(@user).balance
    ShopOrder.place!(user: @user, item: shop_items(:stipend), quantity: 1)
    assert_raises(ShopOrder::Refused, match: /more approved XP/) { ShopOrder.place!(user: @user, item: shop_items(:sticker), quantity: 1) }
    assert_raises(ShopOrder::Refused, match: /more approved XP/) { ShopOrder.place!(user: @user, item: shop_items(:stipend), quantity: 1) }
  end

  test "event items can take it below zero, with approved XP and saying they're coming" do
    unlock_events(@user) do
      assert_raises(ShopOrder::Refused, match: /coming to the event/) { ShopOrder.place!(user: @user, item: shop_items(:hotel), quantity: 2) }
      order = ShopOrder.place!(user: @user, item: shop_items(:hotel), quantity: 2, flights: true)
      assert order.flights_confirmed_at
      assert_equal(-60, ShopBalance.new(@user).balance)
    end
  end

  test "an item with options is bought by picking them, one each, never the same one twice" do
    nights = shop_items(:sticker)
    nights.update!(options: [ "10/12", " 14/12 ", "", "10/12" ], per_person_limit: 3)
    assert_equal [ "10/12", "14/12" ], nights.options

    assert_raises(ShopOrder::Refused, match: /Pick one/) { ShopOrder.place!(user: @user, item: nights, quantity: 1) }
    assert_raises(ShopOrder::Refused, match: /options listed/) { ShopOrder.place!(user: @user, item: nights, quantity: 1, options: [ "11/12" ]) }

    order = ShopOrder.place!(user: @user, item: nights, quantity: 9, options: [ "14/12", "10/12" ])
    assert_equal [ "10/12", "14/12" ], order.options
    assert_equal [ 2, 20 ], [ order.quantity, order.total ]
    assert_raises(ShopOrder::Refused, match: /already have 14\/12/) { ShopOrder.place!(user: @user, item: nights, quantity: 1, options: [ "14/12" ]) }

    order.cancel!(by: users(:admin))
    assert_equal [ "14/12" ], ShopOrder.place!(user: @user, item: nights, quantity: 1, options: [ "14/12" ]).options
  end

  test "cancelling or dropping gives the stock and the XP back and tells the buyer" do
    shirt = shop_items(:shirt)
    order = ShopOrder.place!(user: @user, item: shirt, quantity: 2)
    assert_enqueued_with(job: ShopOrderNotifyJob, args: [ order, "cancelled" ]) { order.cancel!(by: users(:admin)) }
    assert_equal 3, shirt.reload.stock
    assert_equal 100, ShopBalance.new(@user).balance
    assert_equal users(:admin), order.closed_by
    assert_raises(ShopOrder::Refused) { order.cancel!(by: users(:admin)) }
  end

  test "posted items ask Hack Club Auth for the address" do
    assert_enqueued_with(job: ShopOrderAddressJob) { ShopOrder.place!(user: @user, item: shop_items(:shirt), quantity: 1) }
    assert_no_enqueued_jobs(only: ShopOrderAddressJob) { ShopOrder.place!(user: @user, item: shop_items(:sticker), quantity: 1) }
  end

  test "the buyer asks to cancel and staff decide" do
    order = ShopOrder.place!(user: @user, item: shop_items(:sticker), quantity: 1)
    assert_raises(ShopOrder::Refused, match: /why/) { order.request_cancel!(" ") }
    order.request_cancel!("Wrong one")
    assert order.cancel_requested?

    assert_enqueued_with(job: ShopOrderNotifyJob, args: [ order, "cancel_declined" ]) { order.decline_cancel!(by: users(:admin)) }
    assert_not order.reload.cancel_requested?

    order.mark_sent!(by: users(:admin), note: "Tracking 123")
    assert order.sent?
    assert_equal "Tracking 123", order.staff_note
    assert_raises(ShopOrder::Refused, match: /haven't been sent/) { order.request_cancel!("Too late") }
  end

  test "after the deadline, event orders of people who didn't qualify are dropped" do
    travel_to_race
    order = unlock_events(@user) { ShopOrder.place!(user: @user, item: shop_items(:hotel), quantity: 1, flights: true) }
    sticker = ShopOrder.place!(user: @user, item: shop_items(:sticker), quantity: 1)

    assert_raises(ShopOrder::Refused, match: /deadline/) { ShopOrder.drop_unqualified!(by: users(:admin)) }

    travel_to DailyGoal::DEADLINE + 1.minute do
      assert_equal 1, ShopOrder.drop_unqualified!(by: users(:admin)), "no approved project, so not the final stage"
    end
    assert order.reload.dropped?
    assert sticker.reload.pending?
  end

  test "after the deadline, event orders of people who qualified stay" do
    order = unlock_events(@user) { ShopOrder.place!(user: @user, item: shop_items(:hotel), quantity: 1, flights: true) }
    projects(:station).update!(approved: true)

    travel_to DailyGoal::DEADLINE + 1.minute do
      assert_equal 0, ShopOrder.drop_unqualified!(by: users(:admin))
    end
    assert order.reload.pending?
  end

  private

  def unlock_events(user)
    original = ShopBalance.instance_method(:event_unlocked?)
    ShopBalance.define_method(:event_unlocked?) { true }
    yield
  ensure
    ShopBalance.define_method(:event_unlocked?, original)
  end
end
