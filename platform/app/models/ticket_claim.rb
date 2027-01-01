# frozen_string_literal: true

# Someone's claim to a ticket to the trip, made once they'd reached their TicketLine. Claiming is closed: these are the
# claims made before then. Claimed short of the final stage's XP (ShopBalance::QUALIFYING_XP), they promised to make up
# the rest by FlightCheck::QUALIFY_BY (`owed_xp`); claimed without an approved build, they promised to build and submit
# what they designed (`promised_build`). Either way they signed by typing their email. A waiting claim approves itself
# once a review brings its approved XP to AUTO_APPROVE_XP; staff approve or reject the rest at /admin/ticket-claims.
# Approved, they're added to the event on Attend and to the ticket holders' Slack channels.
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
class TicketClaim < ApplicationRecord
  include PublicIdentifiable
  set_public_id_prefix :tkt
  has_paper_trail

  STATUSES = %w[pending approved rejected].freeze
  AUTO_APPROVE_XP = Evolution::ON_TRACK_XP

  belongs_to :user
  belongs_to :decided_by, class_name: "User", optional: true

  validates :status, inclusion: { in: STATUSES }
  validates :signed_email, :signed_at, presence: true, if: :promised?

  # Waiting on staff or approved: a place on the trip (User.ticket_holders).
  scope :holding, -> { where(status: %w[pending approved]) }
  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  # Approves the waiting claims of people on `project` whose approved XP has now reached AUTO_APPROVE_XP, after one of
  # its submissions was approved (SubmissionReview).
  def self.approve_reached(project)
    where(status: "pending", user_id: Journal.kept.where(project:).select(:user_id)).includes(:user).find_each do |claim|
      claim.decide!("approved", by: nil) if TicketLine.new(claim.user).approved >= AUTO_APPROVE_XP
    end
  end

  # Staff can change their mind, so a decided claim can be decided again. Approving adds them to the event on Attend
  # (AttendParticipantJob) and the ticket holders' channels (JoinTicketChannelJob); approving again sends them again.
  def decide!(status, by:)
    update!(status:, decided_by: by, decided_at: Time.current)
    return unless approved?

    AttendParticipantJob.perform_later(self) if attend_added_at.nil?
    JoinTicketChannelJob.perform_later(user)
  end

  def approved? = status == "approved"
  def auto_approved? = approved? && !granted? && decided_by_id.nil?

  def promised? = owed_xp.positive? || promised_build
end
