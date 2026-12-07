require "test_helper"

class TicketClaimsTest < ActionDispatch::IntegrationTest
  setup do
    Flipper.enable(TicketLine::FLAG)
    submit_design(projects(:station)).update!(status: "approved")
    user = users(:member).reload
    # One short of TicketClaim::AUTO_APPROVE_XP approved; XP still waiting on review takes them past their line.
    user.xp_entries.create!(kind: "transfer", amount: TicketClaim::AUTO_APPROVE_XP - 1 - TicketLine.new(user).approved, day: Date.current)
    sign_in_as users(:member)
  end

  test "claims with the signed promise" do
    post ticket_claim_path, params: { signature: users(:member).email }
    assert_redirected_to home_path
    assert_equal "pending", users(:member).reload.ticket_claim.status
  end

  test "a wrong signature claims nothing" do
    post ticket_claim_path, params: { signature: "nope@example.com" }
    assert_redirected_to home_path
    assert_nil users(:member).reload.ticket_claim
  end

  test "an unverified identity claims nothing, and the dashboard asks Hack Club Auth again" do
    users(:member).update!(verification_status: "needs_submission", hca_scopes: "openid address")
    with_env("HCA_CLIENT_ID" => "id", "HCA_CLIENT_SECRET" => "secret") do
      assert_enqueued_with(job: RefreshVerificationJob, args: [ users(:member) ]) do
        post ticket_claim_path, params: { signature: users(:member).email }
      end
      assert_nil users(:member).reload.ticket_claim

      assert_enqueued_with(job: RefreshVerificationJob, args: [ users(:member) ]) do
        assert inertia_props(home_path, "Home/Index")["ticket"]["verify_url"]
      end
    end
  end

  test "nothing without the flag" do
    Flipper.disable(TicketLine::FLAG)
    post ticket_claim_path, params: { signature: users(:member).email }
    assert_nil users(:member).reload.ticket_claim
  end

  test "admins approve" do
    post ticket_claim_path, params: { signature: users(:member).email }
    claim = users(:member).reload.ticket_claim
    sign_in_as users(:admin)
    patch admin_ticket_claim_path(claim), params: { status: "approved" }
    assert_equal [ "approved", users(:admin) ], [ claim.reload.status, claim.decided_by ]
  end

  test "admins find someone and let them qualify with a memo" do
    sign_in_as users(:admin)
    matches = load_deferred(admin_ticket_claims_path(person_query: users(:member).display_name), "Admin/TicketClaims/Index", "person_matches")["person_matches"]
    match = matches.find { it["id"] == users(:member).public_id }
    assert_equal [ users(:member).reload.xp, nil, false ], match.values_at("xp", "claim", "granted")

    post admin_ticket_claims_path, params: { grant: { user: users(:member).public_id, memo: "Helped run the workshop" } }
    grant = users(:member).reload.ticket_grant
    assert_equal [ "Helped run the workshop", users(:admin) ], [ grant.memo, grant.granted_by ]
    assert_nil users(:member).ticket_claim, "they claim it themselves"

    rows = load_deferred(admin_ticket_claims_path(status: "granted"), "Admin/TicketClaims/Index", "grants")["grants"]
    assert_equal [ [ users(:member).public_id, "Helped run the workshop", users(:admin).display_name, nil ] ],
      rows.map { it.values_at("memo", "granted_by", "claim").unshift(it["person"]["id"]) }
  end

  test "members can't grant tickets" do
    post admin_ticket_claims_path, params: { grant: { user: users(:member).public_id, memo: "Me" } }
    assert_nil users(:member).reload.ticket_grant
  end

  test "members can't decide claims" do
    post ticket_claim_path, params: { signature: users(:member).email }
    claim = users(:member).reload.ticket_claim
    patch admin_ticket_claim_path(claim), params: { status: "approved" }
    assert_equal "pending", claim.reload.status
  end
end
