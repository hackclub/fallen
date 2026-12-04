require "test_helper"

class ShopOrderPolicyTest < ActiveSupport::TestCase
  test "people signed in with Hack Club Auth buy; trial and banned accounts don't" do
    assert ShopOrderPolicy.new(users(:member), ShopOrder).create?
    assert_not ShopOrderPolicy.new(users(:banned), ShopOrder).create?
    assert_not ShopOrderPolicy.new(User.new(roles: %w[user]), ShopOrder).create?, "trial"
    assert_not ShopOrderPolicy.new(nil, ShopOrder).create?
  end

  test "only the buyer asks to cancel, once, before it's sent" do
    order = ShopOrder.new(user: users(:member), status: "pending")
    assert ShopOrderPolicy.new(users(:member), order).cancel?
    assert_not ShopOrderPolicy.new(users(:admin), order).cancel?

    order.cancel_requested_at = Time.current
    assert_not ShopOrderPolicy.new(users(:member), order).cancel?
    assert_not ShopOrderPolicy.new(users(:member), ShopOrder.new(user: users(:member), status: "sent")).cancel?
  end

  test "people see only their own orders" do
    scope = ShopOrderPolicy::Scope.new(users(:member), ShopOrder).resolve
    assert_includes scope.to_sql, users(:member).id.to_s
    assert_empty ShopOrderPolicy::Scope.new(nil, ShopOrder).resolve
  end
end
