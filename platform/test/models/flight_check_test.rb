require "test_helper"

class FlightCheckTest < ActiveSupport::TestCase
  setup do
    travel_to_race
    @member = users(:member)
    @member.update_columns(xp: 650)
    Flipper.enable(TicketLine::FLAG)
  end

  test "asked only with TicketLine's flag" do
    @member.update!(flight_check_seen_at: nil)
    Flipper.disable(TicketLine::FLAG)
    assert_not FlightCheck.due?(@member)
  end

  test "due until answered, and not after the deadline it counts down to" do
    @member.update!(flight_check_seen_at: nil)
    assert FlightCheck.due?(@member)
    travel_to(DailyGoal::DEADLINE) { assert_not FlightCheck.due?(@member) }
  end

  test "only for people close to the XP to come" do
    @member.update_columns(xp: FlightCheck::MIN_XP - 1, flight_check_seen_at: nil)
    assert_not FlightCheck.due?(@member)
  end

  test "where they stand: XP against their line, and the deadlines" do
    props = FlightCheck.new(@member).props
    assert_equal Evolution::ON_TRACK_XP - 650, props[:xp_left]
    assert_equal (DailyGoal::DEADLINE - FlightCheck::REVIEW_HOURS.hours).iso8601, props[:submit_by]
    assert_equal ShopBalance::QUALIFYING_XP, props[:qualifying_xp]
    assert_not props[:qualified], "nothing approved yet"

    @member.update_columns(xp: Evolution::ON_TRACK_XP + 20)
    assert_equal 0, FlightCheck.new(@member).props[:xp_left]
  end

  test "their design: none, waiting, bumped, sent back, approved once signed off" do
    assert_equal "none", design
    submission = waiting_design
    assert_equal "waiting", design
    submission.bump!
    assert_equal "bumped", design
    submission.update_columns(status: "returned", decided_at: Time.current)
    assert_equal "returned", design
    submission.update_columns(status: "approved")
    assert_equal "approved", design
  end

  test "the admin's project approval alone isn't an approved design" do
    projects(:station).update!(approved: true)
    assert_equal "none", design
  end

  test "every answer is kept, with where they stood" do
    submission = waiting_design
    FlightCheck.new(@member).answer!("yes", bump: true)
    FlightCheck.new(@member).answer!("maybe")

    first, second = @member.flight_check_answers.order(:id)
    assert_equal [ "yes", 650, "waiting", true ], [ first.answer, first.xp, first.design, first.bumped ]
    assert_equal [ "maybe", "bumped", false ], [ second.answer, second.design, second.bumped ]
    assert submission.reload.bumped_at?
    assert @member.reload.flight_check_seen_at?
  end

  test "booked and maybe can bump too, but not a no" do
    submission = waiting_design
    FlightCheck.new(@member).answer!("no", bump: true)
    assert_nil submission.reload.bumped_at
    FlightCheck.new(@member).answer!("maybe", bump: true)
    assert submission.reload.bumped_at?
  end

  test "refuses an answer it doesn't know" do
    @member.update_columns(flight_check_seen_at: nil)
    assert_raises(ActiveRecord::RecordInvalid) { FlightCheck.new(@member).answer!("perhaps") }
    assert_nil @member.reload.flight_check_seen_at
  end

  test "bumped designs come first in the queue, after what was sent back" do
    older = Submission.create!(project: projects(:unlinked), user: @member, repo_url: "https://github.com/example/older", created_at: 1.day.ago)
    newer = waiting_design
    assert_equal [ older, newer ], Submission.queue_for(users(:admin)).to_a
    newer.bump!
    assert_equal [ newer, older ], Submission.queue_for(users(:admin)).to_a
  end

  test "designs from someone whose travel is booked come before bumped ones" do
    bumped = Submission.create!(project: projects(:admins), user: users(:admin), repo_url: "https://github.com/example/older", created_at: 1.day.ago, bumped_at: Time.current)
    booked = waiting_design
    assert_equal [ bumped, booked ], Submission.queue_for(users(:admin)).to_a
    FlightCheckAnswer.create!(user: @member, answer: "booked", design: "waiting", xp: 650)
    assert_equal [ booked, bumped ], Submission.queue_for(users(:admin)).to_a
  end

  private

  def design = FlightCheck.new(@member).design
  def waiting_design = Submission.create!(project: projects(:station), user: @member, repo_url: "https://github.com/example/station")
end
