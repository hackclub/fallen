require "test_helper"

class Admin::FlightCheckAnswerPolicyTest < ActiveSupport::TestCase
  test "only admins see answers" do
    FlightCheck.new(users(:member)).answer!("yes")
    assert Admin::FlightCheckAnswerPolicy.new(users(:admin), FlightCheckAnswer).index?
    assert_not Admin::FlightCheckAnswerPolicy.new(users(:member), FlightCheckAnswer).index?
    assert_not Admin::FlightCheckAnswerPolicy.new(nil, FlightCheckAnswer).index?
    assert_equal 1, Admin::FlightCheckAnswerPolicy::Scope.new(users(:admin), FlightCheckAnswer).resolve.count
    assert_empty Admin::FlightCheckAnswerPolicy::Scope.new(users(:member), FlightCheckAnswer).resolve
  end
end
