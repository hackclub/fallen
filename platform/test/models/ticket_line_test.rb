require "test_helper"

class TicketLineTest < ActiveSupport::TestCase
  setup { @user = users(:member) }

  test "without approved work nobody qualifies, however much XP is waiting or given as bonuses" do
    @user.xp_entries.create!(kind: "transfer", amount: Evolution::ON_TRACK_XP, day: Date.current)
    line = TicketLine.new(@user.reload)
    assert_equal Evolution::ON_TRACK_XP, line.line
    assert_equal 0, line.approved, "nothing is approved without an approved project"
    assert_equal @user.xp, line.waiting
    assert_not line.qualified?, "no approved journal behind it"
  end

  test "an honest cut brings the line down by the XP it took, and the person stays exactly as close" do
    submission = approve_station
    before = TicketLine.new(@user.reload).as_json
    to_go = before[:line] - before[:approved]

    cut(journals(:first), submission, 30, "More time than the journal shows")
    after = TicketLine.new(@user.reload)
    lost = before[:approved] - after.approved
    assert_operator lost, :>, 0
    assert_equal lost, after.forgiven
    assert_equal Evolution::ON_TRACK_XP - lost, after.line
    assert_equal to_go, after.line - after.approved
  end

  test "a later review in a submission sent back doesn't take the forgiveness away" do
    submission = approve_station
    cut(journals(:first), submission, 30, "More time than the journal shows")
    forgiven = TicketLine.new(@user.reload).forgiven
    returned = Submission.create!(project: projects(:station), user: @user, repo_url: "https://github.com/example/station", status: "returned")
    JournalReview.create!(journal: journals(:first), submission: returned, approved_minutes: 30, reason: "Padded or repeated")
    assert_equal forgiven, TicketLine.new(@user.reload).forgiven
  end

  test "padding isn't forgiven" do
    submission = approve_station
    cut(journals(:first), submission, 30, "Padded or repeated")
    assert_equal 0, TicketLine.new(@user.reload).forgiven
  end

  test "XP not yet approved counts toward the line once a project of theirs is approved" do
    approve_station
    line = TicketLine.new(@user.reload)
    @user.xp_entries.create!(kind: "transfer", amount: line.line - @user.xp, day: Date.current)
    line = TicketLine.new(@user.reload)
    assert_operator line.waiting, :>, 0, "the other project's journals wait for review"
    assert_operator line.approved, :<, line.line
    assert line.qualified?
  end

  test "the line comes down to FLOOR at most" do
    submission = approve_station
    line = TicketLine.new(@user)
    line.instance_variable_set(:@cut_xp, 10_000)
    assert_equal TicketLine::FLOOR, line.line
    assert submission
  end

  test "qualifies at the line once approved XP reaches it" do
    approve_station
    line = TicketLine.new(@user.reload)
    @user.xp_entries.create!(kind: "transfer", amount: line.line - line.approved, day: Date.current)
    assert TicketLine.new(@user.reload).qualified?
  end

  private

  def approve_station
    submit_design(projects(:station)).tap { it.update!(status: "approved") }
  end

  def cut(journal, submission, minutes, reason)
    JournalReview.create!(journal:, submission:, approved_minutes: minutes, reason:)
    journal.update!(reviewed_minutes: minutes)
    XpEntry.sync(journal)
  end
end
