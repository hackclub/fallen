require "test_helper"

# ApplicationController#setup_props: the onboarding, then Slack, then everything else.
class SetupTest < ActionDispatch::IntegrationTest
  test "a newcomer starts the onboarding" do
    sign_in_as users(:newcomer)
    assert_equal({ "step" => "onboarding", "project" => nil, "joined_with" => nil, "rules" => Team.rules.as_json, "goals" => DailyGoal.preview(users(:newcomer)).as_json }, setup_prop)
  end

  test "the onboarding resumes after the project it made" do
    users(:newcomer).projects.create!(title: "Hovercraft")
    sign_in_as users(:newcomer)
    assert_equal({ "step" => "onboarding", "project" => "Hovercraft", "joined_with" => nil, "rules" => Team.rules.as_json, "goals" => DailyGoal.preview(users(:newcomer)).as_json }, setup_prop)
  end

  test "someone who joined a team in the onboarding is not asked to make a project" do
    sign_in_as users(:newcomer)
    projects(:station).memberships.create!(user: users(:newcomer))
    setup = setup_prop
    assert_equal "Weather station", setup["project"]
    assert_equal users(:member).display_name, setup["joined_with"]
  end

  test "after the onboarding, Slack" do
    users(:newcomer).update!(pet: "lulu")
    sign_in_as users(:newcomer)
    with_env("SLACK_CLIENT_ID" => "id", "SLACK_CLIENT_SECRET" => "secret") do
      assert_equal({ "step" => "slack" }, setup_prop)
    end
  end

  test "nothing left once Slack is skipped" do
    users(:newcomer).update!(pet: "lulu", slack_skipped_at: Time.current, welcome_back_seen_at: Time.current, trip_notice_seen_at: Time.current, flight_check_seen_at: Time.current)
    sign_in_as users(:newcomer)
    with_env("SLACK_CLIENT_ID" => "id", "SLACK_CLIENT_SECRET" => "secret") do
      assert_nil setup_prop
    end
  end

  test "nothing left once Slack is connected" do
    sign_in_as users(:member)
    assert_nil setup_prop
  end

  test "after Slack, the welcome back until it's answered" do
    users(:member).update!(welcome_back_seen_at: nil, pronouns: "she/her")
    sign_in_as users(:member)
    assert_equal({ "step" => "welcome_back", "pronouns" => "she/her", "remindable" => true, "hours_left" => DayEndReminder::HOURS_LEFT }, setup_prop)

    post welcome_back_path, params: { pronouns: "she/her" }
    assert_nil setup_prop
  end

  test "after the welcome back, the trip notice until it's read, and never after the trip" do
    users(:member).update!(trip_notice_seen_at: nil)
    sign_in_as users(:member)
    assert_equal({ "step" => "trip_notice" }, setup_prop)

    travel_to(User::TRIP_NOTICE_UNTIL) { assert_nil setup_prop }

    post trip_notice_path
    assert_nil setup_prop
  end

  test "after the trip notice, the flight check until it's answered, with where they stand on the dashboard" do
    users(:member).update!(flight_check_seen_at: nil, xp: FlightCheck::MIN_XP)
    Flipper.enable(TicketLine::FLAG)
    sign_in_as users(:member)
    assert_equal({ "step" => "flight_check" }, setup_prop)
    assert_equal "none", response.parsed_body["props"]["flight_check"]["design"]

    post flight_check_path, params: { answer: "booked" }
    assert_nil setup_prop
    assert_nil response.parsed_body["props"]["flight_check"]
  end

  test "the pet's note that the ticket rule changed, once, and the flight check covers it" do
    users(:member).update!(ticket_update_due: true)
    Flipper.enable(TicketLine::FLAG)
    sign_in_as users(:member)
    assert_equal({ "step" => "ticket_update" }, setup_prop)
    post ticket_update_path
    assert_nil setup_prop
    assert_not users(:member).reload.ticket_update_due

    users(:member).update!(ticket_update_due: true, flight_check_seen_at: nil, xp: FlightCheck::MIN_XP)
    assert_equal({ "step" => "flight_check" }, setup_prop)
    post flight_check_path, params: { answer: "maybe" }
    assert_nil setup_prop
  end

  test "no ticket update note without the flag" do
    users(:member).update!(ticket_update_due: true)
    sign_in_as users(:member)
    assert_nil setup_prop
  end

  test "no flight check data while an earlier step is showing" do
    users(:member).update!(flight_check_seen_at: nil, trip_notice_seen_at: nil, xp: FlightCheck::MIN_XP)
    sign_in_as users(:member)
    assert_equal "trip_notice", setup_prop["step"]
    assert_nil response.parsed_body["props"]["flight_check"]
  end

  test "nothing while impersonating" do
    sign_in_as users(:admin)
    post impersonate_admin_user_path(users(:newcomer))
    assert_nil setup_prop
  end

  private

  def setup_prop
    get home_path, headers: { "X-Inertia" => "true", "X-Inertia-Version" => InertiaRails.configuration.version.to_s }
    assert_response :success
    response.parsed_body["props"]["setup"]
  end
end
