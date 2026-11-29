require "test_helper"

class TripNoticesTest < ActionDispatch::IntegrationTest
  setup { users(:member).update!(trip_notice_seen_at: nil) }

  test "marks it read" do
    sign_in_as users(:member)
    post trip_notice_path
    assert_redirected_to home_path
    assert users(:member).reload.trip_notice_seen_at?
  end

  test "an admin browsing as someone can't read it for them" do
    sign_in_as users(:admin)
    post impersonate_admin_user_path(users(:member))
    post trip_notice_path
    assert_nil users(:member).reload.trip_notice_seen_at
  end

  test "needs a session" do
    post trip_notice_path
    assert_response :redirect
    assert_nil users(:member).reload.trip_notice_seen_at
  end
end
