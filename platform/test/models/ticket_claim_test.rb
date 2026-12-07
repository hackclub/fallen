require "test_helper"

# == Schema Information
#
# Table name: ticket_claims
#
#  id              :bigint           not null, primary key
#  approved_xp     :integer          not null
#  attend_added_at :datetime
#  attend_error    :string
#  decided_at      :datetime
#  granted         :boolean          default(FALSE), not null
#  line            :integer          not null
#  memo            :text
#  owed_xp         :integer          default(0), not null
#  promised_build  :boolean          default(FALSE), not null
#  signed_at       :datetime
#  signed_email    :string
#  status          :string           default("pending"), not null
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  decided_by_id   :bigint
#  user_id         :bigint           not null
#
# Indexes
#
#  index_ticket_claims_on_decided_by_id          (decided_by_id)
#  index_ticket_claims_on_status_and_created_at  (status,created_at)
#  index_ticket_claims_on_user_id                (user_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (decided_by_id => users.id)
#  fk_rails_...  (user_id => users.id)
#
class TicketClaimTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  setup do
    @user = users(:member)
    submit_design(projects(:station)).update!(status: "approved")
  end

  test "not before they reach their line" do
    error = assert_raises(TicketClaim::Refused) { TicketClaim.claim!(@user.reload) }
    assert_match "line", error.message
  end

  test "short of the final stage's XP, they sign the promise with their own email" do
    reach(TicketClaim::AUTO_APPROVE_XP - 1)
    assert_raises(TicketClaim::Refused) { TicketClaim.claim!(@user) }
    assert_raises(TicketClaim::Refused) { TicketClaim.claim!(@user, signature: "someone@else.com") }

    claim = TicketClaim.claim!(@user, signature: " #{@user.email.upcase} ")
    assert_equal "pending", claim.status
    assert_equal ShopBalance::QUALIFYING_XP - TicketLine.new(@user).approved, claim.owed_xp
    assert_equal @user.email.upcase, claim.signed_email
    assert claim.signed_at
  end

  test "past the final stage's XP without an approved build, they promise the build" do
    reach(ShopBalance::QUALIFYING_XP)
    assert_raises(TicketClaim::Refused) { TicketClaim.claim!(@user) }
    claim = TicketClaim.claim!(@user, signature: @user.email)
    assert_equal [ 0, true ], [ claim.owed_xp, claim.promised_build ]
  end

  test "past the final stage's XP with an approved build there's nothing to promise" do
    reach(ShopBalance::QUALIFYING_XP)
    Submission.create!(project: projects(:station), user: @user, repo_url: "https://github.com/example/station", kind: "build", status: "approved")
    claim = TicketClaim.claim!(@user)
    assert_equal [ 0, false ], [ claim.owed_xp, claim.promised_build ]
    assert_nil claim.signed_email
  end

  test "one claim each" do
    reach(ShopBalance::QUALIFYING_XP)
    TicketClaim.claim!(@user, signature: @user.email)
    assert_raises(TicketClaim::Refused) { TicketClaim.claim!(@user, signature: @user.email) }
  end

  test "with enough approved XP the claim approves itself, at the claim or once a review gets them there" do
    reach(TicketClaim::AUTO_APPROVE_XP)
    claim = TicketClaim.claim!(@user, signature: @user.email)
    assert claim.auto_approved?
    assert_nil claim.decided_by
  end

  test "short of it, the claim waits for staff until their approved XP gets there" do
    reach(TicketClaim::AUTO_APPROVE_XP - 1)
    claim = TicketClaim.claim!(@user.reload, signature: @user.email)
    assert_equal "pending", claim.status

    TicketClaim.approve_reached(projects(:station))
    assert_equal "pending", claim.reload.status
    @user.xp_entries.create!(kind: "grant", amount: 1, day: Date.current)
    TicketClaim.approve_reached(projects(:station))
    assert claim.reload.auto_approved?
  end

  test "granted, they qualify with no XP or approved project, claim themselves owing the rest, and it approves itself" do
    Submission.approved.update_all(status: "returned")
    assert_not TicketLine.new(@user.reload).qualified?
    assert_raises(TicketClaim::Refused) { TicketGrant.grant!(@user, memo: " ", by: users(:admin)) }
    TicketGrant.grant!(@user, memo: "Organizer", by: users(:admin))
    assert_raises(TicketClaim::Refused) { TicketGrant.grant!(@user, memo: "Again", by: users(:admin)) }

    line = TicketLine.new(@user.reload)
    assert_equal [ 0, true, true ], [ line.line, line.qualified?, line.as_json[:granted] ]
    assert_raises(TicketClaim::Refused, "they still sign the promise") { TicketClaim.claim!(@user) }

    claim = nil
    assert_enqueued_with(job: AttendParticipantJob) { claim = TicketClaim.claim!(@user, signature: @user.email) }
    assert_equal [ "approved", true, "Organizer", users(:admin), ShopBalance::QUALIFYING_XP, true ],
                 [ claim.status, claim.granted, claim.memo, claim.decided_by, claim.owed_xp, claim.promised_build ]
  end

  test "staff decide, and can change their mind" do
    reach(ShopBalance::QUALIFYING_XP)
    claim = TicketClaim.claim!(@user, signature: @user.email)
    assert_enqueued_with(job: JoinTicketChannelJob, args: [ @user ]) { claim.decide!("approved", by: users(:admin)) }
    assert_equal [ "approved", users(:admin) ], [ claim.status, claim.decided_by ]
    assert_no_enqueued_jobs(only: JoinTicketChannelJob) { claim.decide!("rejected", by: users(:admin)) }
    assert_equal "rejected", claim.reload.status
  end

  test "approving adds them to the event on Attend once, with their legal name from Hack Club Auth" do
    reach(ShopBalance::QUALIFYING_XP)
    claim = TicketClaim.claim!(@user, signature: @user.email)
    @user.update!(hca_token: "token")
    sent = []
    assert_enqueued_with(job: AttendParticipantJob) { claim.decide!("approved", by: users(:admin)) }

    with_env("ATTEND_API_KEY" => "key") do
      stub_method(HCA, :identity, { "first_name" => "Ada", "last_name" => "Lovelace" }) do
        replace_method(Attend, :add_participant, ->(**person) { sent << person }) do
          AttendParticipantJob.perform_now(claim)
          AttendParticipantJob.perform_now(claim)
        end
      end
    end
    assert_equal [ { first_name: "Ada", last_name: "Lovelace", email: @user.email } ], sent
    assert claim.reload.attend_added_at
    assert_no_enqueued_jobs(only: AttendParticipantJob) { claim.decide!("approved", by: users(:admin)) }
  end

  test "Attend failing is kept on the claim for staff to see" do
    reach(ShopBalance::QUALIFYING_XP)
    claim = TicketClaim.claim!(@user, signature: @user.email)
    claim.update!(status: "approved")
    with_env("ATTEND_API_KEY" => "key") do
      replace_method(Attend, :add_participant, ->(**) { raise Attend::Error, "Attend answered 500" }) do
        AttendParticipantJob.perform_now(claim)
      end
    end
    assert_equal "Attend answered 500", claim.reload.attend_error
    assert_nil claim.attend_added_at
  end

  private

  def replace_method(target, name, body)
    original = target.method(name)
    target.define_singleton_method(name, &body)
    yield
  ensure
    target.define_singleton_method(name, original)
  end

  # Enough XP that their approved XP reaches `xp`.
  def reach(xp)
    @user.reload
    @user.xp_entries.create!(kind: "transfer", amount: xp - TicketLine.new(@user).approved, day: Date.current)
    @user.reload
  end
end
