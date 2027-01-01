require "test_helper"

class TicketClaimsTest < ActionDispatch::IntegrationTest
  include InertiaHelper

  setup do
    Flipper.enable(TicketLine::FLAG)
    submit_design(projects(:station)).update!(status: "approved")
    user = users(:member).reload
    user.xp_entries.create!(kind: "transfer", amount: TicketClaim::AUTO_APPROVE_XP - TicketLine.new(user).approved, day: Date.current)
    sign_in_as users(:member)
  end

  test "claiming is closed, even past the line" do
    assert TicketLine.new(users(:member).reload).qualified?
    post "/ticket_claim", params: { signature: users(:member).email }
    assert_response :not_found
    assert_nil users(:member).reload.ticket_claim
    assert_nil home_ticket
  end

  test "home says where a claim stands and what it still owes" do
    claimed
    ticket = home_ticket
    assert_equal [ "pending", 250, TicketClaim::AUTO_APPROVE_XP, ShopBalance::QUALIFYING_XP ], ticket.values_at("status", "owed_xp", "approved", "finish")
    assert_equal users(:member).reload.xp - TicketClaim::AUTO_APPROVE_XP, ticket["waiting"]
  end

  test "admins approve" do
    claim = claimed
    sign_in_as users(:admin)
    patch admin_ticket_claim_path(claim), params: { status: "approved" }
    assert_equal [ "approved", users(:admin) ], [ claim.reload.status, claim.decided_by ]
  end

  test "granting is closed, and admins still see earlier grants" do
    TicketGrant.create!(user: users(:member), memo: "Helped run the workshop", granted_by: users(:admin))
    sign_in_as users(:admin)
    post "/admin/ticket-claims", params: { grant: { user: users(:newcomer).public_id, memo: "Me" } }
    assert_response :not_found
    assert_nil users(:newcomer).reload.ticket_grant

    rows = load_deferred(admin_ticket_claims_path(status: "granted"), "Admin/TicketClaims/Index", "grants")["grants"]
    assert_equal [ [ users(:member).public_id, "Helped run the workshop", users(:admin).display_name, nil ] ],
      rows.map { it.values_at("memo", "granted_by", "claim").unshift(it["person"]["id"]) }
  end

  test "members can't decide claims" do
    claim = claimed
    patch admin_ticket_claim_path(claim), params: { status: "approved" }
    assert_equal "pending", claim.reload.status
  end

  private

  def home_ticket = inertia_props(home_path, "Home/Index")["ticket"]

  def claimed
    TicketClaim.create!(user: users(:member), approved_xp: 750, line: 750, owed_xp: 250, signed_email: users(:member).email, signed_at: Time.current)
  end
end
