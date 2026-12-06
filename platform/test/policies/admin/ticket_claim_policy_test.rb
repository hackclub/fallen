require "test_helper"

class Admin::TicketClaimPolicyTest < ActiveSupport::TestCase
  test "only admins see and decide claims" do
    assert Admin::TicketClaimPolicy.new(users(:admin), TicketClaim).index?
    assert Admin::TicketClaimPolicy.new(users(:admin), TicketClaim).update?
    assert_not Admin::TicketClaimPolicy.new(users(:member), TicketClaim).index?
    assert_not Admin::TicketClaimPolicy.new(users(:member), TicketClaim).update?
    assert_empty Admin::TicketClaimPolicy::Scope.new(users(:member), TicketClaim).resolve
  end
end
