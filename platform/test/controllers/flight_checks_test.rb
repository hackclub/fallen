require "test_helper"

class FlightChecksTest < ActionDispatch::IntegrationTest
  setup do
    travel_to_race
    users(:member).update!(flight_check_seen_at: nil, xp: FlightCheck::MIN_XP)
    Flipper.enable(TicketLine::FLAG)
  end

  test "records the answer and bumps a waiting design" do
    submission = Submission.create!(project: projects(:station), user: users(:member), repo_url: "https://github.com/example/station")
    sign_in_as users(:member)
    post flight_check_path, params: { answer: "yes", bump: true }
    assert_redirected_to home_path
    assert_equal "yes", users(:member).flight_check_answers.sole.answer
    assert submission.reload.bumped_at?
  end

  test "refused when it isn't being asked, so nobody can bump their way up the queue" do
    submission = Submission.create!(project: projects(:station), user: users(:member), repo_url: "https://github.com/example/station")
    users(:member).update!(xp: FlightCheck::MIN_XP - 1)
    sign_in_as users(:member)
    post flight_check_path, params: { answer: "yes", bump: true }
    assert_empty FlightCheckAnswer.all
    assert_nil submission.reload.bumped_at
  end

  test "an unknown answer leaves it due" do
    sign_in_as users(:member)
    post flight_check_path, params: { answer: "perhaps" }
    assert_nil users(:member).reload.flight_check_seen_at
    assert_empty FlightCheckAnswer.all
  end

  test "an admin browsing as someone can't answer for them" do
    sign_in_as users(:admin)
    post impersonate_admin_user_path(users(:member))
    post flight_check_path, params: { answer: "booked" }
    assert_nil users(:member).reload.flight_check_seen_at
  end

  test "needs a session" do
    post flight_check_path, params: { answer: "booked" }
    assert_response :redirect
    assert_nil users(:member).reload.flight_check_seen_at
  end

  test "admins see every answer, by answer" do
    FlightCheck.new(users(:member)).answer!("maybe")
    FlightCheck.new(users(:admin)).answer!("booked")
    sign_in_as users(:admin)

    props = load_deferred(admin_flight_checks_path, "Admin/FlightChecks/Index", "answers", "pagy", "counts")
    assert_equal({ "maybe" => 1, "booked" => 1 }, props["counts"])
    assert_equal [ "booked", "maybe" ], props["answers"].pluck("answer")
    assert_equal users(:member).public_id, props["answers"].last["person"]["id"]

    props = load_deferred(admin_flight_checks_path(answer: "maybe"), "Admin/FlightChecks/Index", "answers", "pagy")
    assert_equal [ "maybe" ], props["answers"].pluck("answer")
  end

  test "the admin page is admins only" do
    sign_in_as users(:member)
    get admin_flight_checks_path
    assert_response :not_found
  end
end
