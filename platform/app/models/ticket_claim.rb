# frozen_string_literal: true

# Someone's claim to a ticket to the trip, once they've reached their TicketLine. Claimed short of the final stage's
# XP (ShopBalance::QUALIFYING_XP), they promise to make up the rest by FlightCheck::QUALIFY_BY (`owed_xp`); claimed
# without an approved build, they promise to build and submit what they designed (`promised_build`). Either way they
# sign by typing their email. A claim with AUTO_APPROVE_XP approved XP behind it approves itself, at the claim or once
# a review gets them there; staff approve or reject the rest at /admin/ticket-claims. Approved, they're added to the
# event on Attend and to the ticket holders' Slack channels.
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

  class Refused < StandardError; end

  STATUSES = %w[pending approved rejected].freeze
  AUTO_APPROVE_XP = Evolution::ON_TRACK_XP

  belongs_to :user
  belongs_to :decided_by, class_name: "User", optional: true

  validates :status, inclusion: { in: STATUSES }
  validates :signed_email, :signed_at, presence: true, if: :promised?

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  # Whether `user` has had a build approved, on any project they're on.
  def self.built?(user) = Submission.approved.exists?(kind: "build", project: Project.kept.involving(user))

  # Claims a ticket for `user`, or raises Refused saying why. `signature` is the email they typed to sign the promise,
  # needed when they're short of the final stage's XP or have no approved build.
  def self.claim!(user, signature: nil)
    raise Refused, "You've already claimed your ticket" if exists?(user:)
    raise Refused, "Verify your identity with Hack Club Auth first" if user.needs_verification?

    ticket = TicketLine.new(user)
    raise Refused, "You haven't reached your line yet" unless ticket.qualified?

    owed = [ ShopBalance::QUALIFYING_XP - ticket.approved, 0 ].max
    build = !built?(user)
    promised = owed.positive? || build
    signed = signature.to_s.strip
    raise Refused, "Type your email exactly as it's shown to sign" if promised && !signed.casecmp?(user.email)

    claim = create!(user:, approved_xp: ticket.approved, line: ticket.line, owed_xp: owed, promised_build: build,
      signed_email: (signed if promised), signed_at: (Time.current if promised))
    claim.decide!("approved", by: nil) if ticket.approved >= AUTO_APPROVE_XP
    claim
  rescue ActiveRecord::RecordNotUnique
    raise Refused, "You've already claimed your ticket"
  end

  # Gives `user` a ticket from staff (`by`), whatever their XP, with `memo` saying why. A claim they already made that
  # wasn't approved becomes the grant.
  def self.grant!(user, memo:, by:)
    memo = memo.to_s.strip
    raise Refused, "Say why in the memo" if memo.blank?
    claim = find_or_initialize_by(user:)
    raise Refused, "#{user.display_name} already has a ticket" if claim.approved?

    ticket = TicketLine.new(user)
    claim.assign_attributes(approved_xp: ticket.approved, line: ticket.line, owed_xp: 0, promised_build: false, granted: true, memo:)
    claim.decide!("approved", by:)
    claim
  rescue ActiveRecord::RecordNotUnique
    raise Refused, "#{user.display_name} already has a ticket"
  end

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

  def as_json(*) = { status:, owed_xp:, promised_build:, claimed_at: created_at.iso8601 }
end
