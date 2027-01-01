require "test_helper"

class Admin::ShopPoliciesTest < ActiveSupport::TestCase
  setup do
    @reviewer = User.new(roles: %w[user design_reviewer])
    @pending = ShopOrder.new(status: "pending", category: "event", shop_item: shop_items(:shirt))
  end

  test "admins change what the shop sells; staff and members don't" do
    %i[index? create? update?].each do |action|
      assert Admin::ShopItemPolicy.new(users(:admin), ShopItem).public_send(action), action
      assert_not Admin::ShopItemPolicy.new(@reviewer, ShopItem).public_send(action), action
      assert_not Admin::ShopItemPolicy.new(users(:member), ShopItem).public_send(action), action
    end
    assert Admin::ShopItemPolicy.new(users(:admin), shop_items(:sticker)).destroy?
    assert_not Admin::ShopItemPolicy.new(users(:admin), ShopItem.new(discarded_at: Time.current)).destroy?
  end

  test "staff handle orders; members don't" do
    [ users(:admin), @reviewer ].each do |staff|
      policy = Admin::ShopOrderPolicy.new(staff, @pending)
      assert policy.index?
      assert policy.mark_sent?
      assert policy.cancel?
      assert policy.drop?
      assert policy.address?
      assert_not policy.reopen?
      assert_not policy.decline_cancel?
    end
    assert_not Admin::ShopOrderPolicy.new(users(:member), @pending).index?
    assert_not Admin::ShopOrderPolicy.new(users(:member), @pending).mark_sent?
    assert_empty Admin::ShopOrderPolicy::Scope.new(users(:member), ShopOrder).resolve
  end

  test "what each state allows" do
    sent = ShopOrder.new(status: "sent", category: "general", shop_item: shop_items(:sticker))
    policy = Admin::ShopOrderPolicy.new(users(:admin), sent)
    assert policy.reopen?
    assert policy.cancel?
    assert_not policy.mark_sent?
    assert_not policy.drop?, "only event items are dropped"
    assert_not policy.address?, "not posted"

    @pending.cancel_requested_at = Time.current
    assert Admin::ShopOrderPolicy.new(users(:admin), @pending).decline_cancel?
    assert_not Admin::ShopOrderPolicy.new(users(:admin), ShopOrder.new(status: "cancelled", shop_item: shop_items(:shirt))).cancel?
  end

  test "dropping the unqualified waits for the deadline" do
    travel_to_race
    assert_not Admin::ShopOrderPolicy.new(users(:admin), ShopOrder).drop_unqualified?
    travel_to(DailyGoal::DEADLINE + 1.minute) { assert Admin::ShopOrderPolicy.new(users(:admin), ShopOrder).drop_unqualified? }
  end
end
