require "test_helper"

# == Schema Information
#
# Table name: ticket_claims
#
#  id             :bigint           not null, primary key
#  approved_xp    :integer          not null
#  decided_at     :datetime
#  line           :integer          not null
#  owed_xp        :integer          default(0), not null
#  promised_build :boolean          default(FALSE), not null
#  signed_at      :datetime
#  signed_email   :string
#  status         :string           default("pending"), not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  decided_by_id  :bigint
#  user_id        :bigint           not null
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
  setup do
    @user = users(:member)
    submit_design(projects(:station)).update!(status: "approved")
  end

  test "not before they reach their line" do
    error = assert_raises(TicketClaim::Refused) { TicketClaim.claim!(@user.reload) }
    assert_match "line", error.message
  end

  test "short of the final stage's XP, they sign the promise with their own email" do
    reach(Evolution::ON_TRACK_XP)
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

  test "staff decide, and can change their mind" do
    reach(ShopBalance::QUALIFYING_XP)
    claim = TicketClaim.claim!(@user, signature: @user.email)
    claim.decide!("approved", by: users(:admin))
    assert_equal [ "approved", users(:admin) ], [ claim.status, claim.decided_by ]
    claim.decide!("rejected", by: users(:admin))
    assert_equal "rejected", claim.reload.status
  end

  private

  # Enough XP that their approved XP reaches `xp`.
  def reach(xp)
    @user.reload
    @user.xp_entries.create!(kind: "transfer", amount: xp - TicketLine.new(@user).approved, day: Date.current)
    @user.reload
  end
end
