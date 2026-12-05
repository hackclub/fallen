# frozen_string_literal: true

# The flight check over the dashboard (components/flight-check/FlightCheck.svelte), once, before the Shenzhen trip, for
# people close to the XP to come (Evolution::ON_TRACK_XP, MIN_XP): their pet asks whether their travel is booked, tells
# them what it takes to come and to stay qualified, and how close they are. Those coming whose design is waiting for
# review can bump it to the front of the queue. Every answer is kept (FlightCheckAnswer) for /admin/flight-checks.
class FlightCheck
  ANSWERS = %w[booked yes maybe no].freeze
  # Answers from people coming or thinking about it, who are offered the bump.
  BUMPABLE = %w[booked yes maybe].freeze
  # Their design: an approved one signed off, one waiting for review (bumped or not), the last one sent back for
  # changes or rejected, or none sent.
  DESIGNS = %w[approved waiting bumped returned rejected none].freeze
  # What the pet promises for a design sent in now.
  REVIEW_HOURS = 30
  # Close enough to Evolution::ON_TRACK_XP to be asked.
  MIN_XP = 650
  # Coming takes Evolution::ON_TRACK_XP and an approved design by the deadline (DailyGoal::DEADLINE); the full
  # qualification, the final stage's XP and an approved build (Project#approved?), is still due by this.
  QUALIFY_BY = Date.new(2027, 1, 9)

  # Not past the deadline it counts down to (DailyGoal::DEADLINE).
  def self.due?(user) = user.xp >= MIN_XP && user.flight_check_seen_at.nil? && Time.current < DailyGoal::DEADLINE

  attr_reader :user

  def initialize(user)
    @user = user
  end

  def props
    {
      xp: user.xp, on_track_xp: Evolution::ON_TRACK_XP, xp_left: [ Evolution::ON_TRACK_XP - user.xp, 0 ].max, design:,
      on_track_by: DailyGoal::DEADLINE.iso8601, submit_by: (DailyGoal::DEADLINE - REVIEW_HOURS.hours).iso8601, review_hours: REVIEW_HOURS,
      qualify_by: QUALIFY_BY.iso8601, qualifying_xp: Evolution::STAGE_XP.last
    }
  end

  # Raises ActiveRecord::RecordInvalid for an answer it doesn't know.
  def answer!(answer, bump: false)
    bump &&= answer.in?(BUMPABLE) && waiting.present? && !waiting.bumped_at?
    User.transaction do
      FlightCheckAnswer.create!(user:, answer:, bumped: bump, xp: user.xp, design:)
      user.update!(flight_check_seen_at: Time.current)
      waiting.bump! if bump
    end
  end

  def design
    @design ||= if submissions.approved.exists? then "approved"
    elsif waiting then waiting.bumped_at? ? "bumped" : "waiting"
    else submissions.decided.order(decided_at: :desc, id: :desc).pick(:status) || "none"
    end
  end

  private

  def submissions = Submission.where(project: Project.kept.involving(user))
  def waiting = defined?(@waiting) ? @waiting : (@waiting = submissions.pending.order(:created_at, :id).first)
end
