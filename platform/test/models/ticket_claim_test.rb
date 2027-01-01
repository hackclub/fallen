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

  test "a waiting claim approves itself once a review gets their approved XP there" do
    reach(TicketClaim::AUTO_APPROVE_XP - 1)
    claim = claimed
    TicketClaim.approve_reached(projects(:station))
    assert_equal "pending", claim.reload.status

    @user.xp_entries.create!(kind: "grant", amount: 1, day: Date.current)
    TicketClaim.approve_reached(projects(:station))
    assert claim.reload.auto_approved?
  end

  test "a promise is signed" do
    assert_not TicketClaim.new(user: @user, approved_xp: 0, line: 750, owed_xp: 1000).valid?
    assert TicketClaim.new(user: @user, approved_xp: 1000, line: 750).valid?
  end

  test "ticket holders have a claim waiting or approved, or a staff grant; reaching the line isn't enough" do
    reach(ShopBalance::QUALIFYING_XP)
    assert TicketLine.new(@user).qualified?
    assert_not @user.ticket_holder?

    claim = claimed
    assert @user.ticket_holder?
    claim.update!(status: "approved")
    assert @user.ticket_holder?
    claim.update!(status: "rejected")
    assert_not @user.ticket_holder?

    TicketGrant.create!(user: @user, memo: "Organizer")
    assert @user.ticket_holder?
    assert_equal [ @user ], User.ticket_holders.to_a
  end

  test "staff decide, and can change their mind" do
    reach(ShopBalance::QUALIFYING_XP)
    claim = claimed
    assert_enqueued_with(job: JoinTicketChannelJob, args: [ @user ]) { claim.decide!("approved", by: users(:admin)) }
    assert_equal [ "approved", users(:admin) ], [ claim.status, claim.decided_by ]
    assert_no_enqueued_jobs(only: JoinTicketChannelJob) { claim.decide!("rejected", by: users(:admin)) }
    assert_equal "rejected", claim.reload.status
  end

  test "approving adds them to the event on Attend once, with their legal name from Hack Club Auth" do
    reach(ShopBalance::QUALIFYING_XP)
    claim = claimed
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
    claim = claimed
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

  def claimed = TicketClaim.create!(user: @user, approved_xp: 0, line: 750, owed_xp: 250, signed_email: @user.email, signed_at: Time.current)

  # Enough XP that their approved XP reaches `xp`.
  def reach(xp)
    @user.reload
    @user.xp_entries.create!(kind: "transfer", amount: xp - TicketLine.new(@user).approved, day: Date.current)
    @user.reload
  end
end
