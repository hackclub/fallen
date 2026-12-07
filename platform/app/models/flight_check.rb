# frozen_string_literal: true

# The flight check over the dashboard (components/flight-check/FlightCheck.svelte), once, before the Shenzhen trip, for
# people close to the XP to come (TicketLine, MIN_XP): their pet asks whether their travel is booked, tells them what it
# takes to come and to stay qualified, and how close they are. Shown with TicketLine's bar, behind the same flag. Those coming whose design is waiting for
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
  # A submission whose project someone said their travel is booked for: they journaled on it or sent it. Reviewed first
  # (Submission.in_queue_order_for), so the people already flying get their answer before the deadline.
  BOOKED_SQL = <<~SQL.squish
    EXISTS (SELECT 1 FROM flight_check_answers WHERE flight_check_answers.answer = 'booked' AND (flight_check_answers.user_id = submissions.user_id
      OR flight_check_answers.user_id IN (SELECT journals.user_id FROM journals WHERE journals.project_id = submissions.project_id AND journals.discarded_at IS NULL)))
  SQL
  # Close enough to Evolution::ON_TRACK_XP to be asked.
  MIN_XP = 650
  # Coming takes their TicketLine and an approved design by the deadline (DailyGoal::DEADLINE); the final stage's XP,
  # approved, is still due by this. No build needs to be approved.
  QUALIFY_BY = Date.new(2027, 1, 9)

  # Not past the deadline it counts down to (DailyGoal::DEADLINE).
  def self.due?(user)
    user.xp >= MIN_XP && user.flight_check_seen_at.nil? && Time.current < DailyGoal::DEADLINE && Flipper.enabled?(TicketLine::FLAG, user)
  end

  attr_reader :user

  def initialize(user)
    @user = user
  end

  # `xp` counts what's waiting on review too, so `xp_left` is what they still have to log; `qualified` is TicketLine's.
  def props
    ticket = TicketLine.new(user)
    {
      xp: user.xp, approved: ticket.approved, line: ticket.line, start: Evolution::ON_TRACK_XP, xp_left: [ ticket.line - user.xp, 0 ].max,
      qualified: ticket.qualified?, design:,
      on_track_by: DailyGoal::DEADLINE.iso8601, submit_by: (DailyGoal::DEADLINE - REVIEW_HOURS.hours).iso8601, review_hours: REVIEW_HOURS,
      qualify_by: QUALIFY_BY.iso8601, qualifying_xp: ShopBalance::QUALIFYING_XP
    }
  end

  # Raises ActiveRecord::RecordInvalid for an answer it doesn't know.
  def answer!(answer, bump: false)
    bump &&= answer.in?(BUMPABLE) && waiting.present? && !waiting.bumped_at?
    User.transaction do
      FlightCheckAnswer.create!(user:, answer:, bumped: bump, xp: user.xp, design:)
      # The flight check tells them the rule as it is now, so the note that it changed isn't needed after it.
      user.update!(flight_check_seen_at: Time.current, ticket_update_due: false)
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
