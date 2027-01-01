require "test_helper"

class AdminTicketsTest < ActionDispatch::IntegrationTest
  include InertiaHelper

  setup do
    submit_design(projects(:station)).update!(status: "approved")
    member = users(:member).reload
    member.xp_entries.create!(kind: "transfer", amount: Evolution::ON_TRACK_XP - TicketLine.new(member).approved, day: Date.current)
  end

  test "the same standing TicketLine gives one person" do
    sign_in_as users(:admin)
    props = inertia_props(admin_tickets_path, "Admin/Tickets/Show")
    row = props["rows"].find { it["person"]["id"] == users(:member).public_id }
    line = TicketLine.new(users(:member).reload)
    assert_equal [ line.approved, line.line, "qualified" ], row.values_at("approved_xp", "ticket_line", "standing")
    assert_equal 1, props["summary"]["qualified"]
  end

  test "an approved claim owes until the XP and the promised build are approved" do
    claim = TicketClaim.create!(user: users(:member), approved_xp: 750, line: 750, owed_xp: 250, promised_build: true, signed_email: users(:member).email, signed_at: Time.current)
    claim.decide!("approved", by: users(:admin))
    sign_in_as users(:admin)
    owing = -> { inertia_props(admin_tickets_path(tab: "owing"), "Admin/Tickets/Show")["rows"].map { it["person"]["id"] } }
    assert_includes owing.call, users(:member).public_id

    users(:member).xp_entries.create!(kind: "grant", amount: ShopBalance::QUALIFYING_XP, day: Date.current)
    assert_includes owing.call, users(:member).public_id, "still owes the build"

    Submission.create!(project: projects(:station), user: users(:member), repo_url: "https://github.com/example/station", kind: "build", status: "approved")
    assert_not_includes owing.call, users(:member).public_id
  end

  test "admins only" do
    sign_in_as users(:member)
    get admin_tickets_path
    assert_response :not_found
  end
end
