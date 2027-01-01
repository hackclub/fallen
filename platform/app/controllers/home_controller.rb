class HomeController < ApplicationController
  allow_trial_access only: :index # Where the onboarding runs
  skip_after_action :verify_authorized # Shows only the current user's own data
  skip_after_action :verify_policy_scoped # Projects go through policy_scope, but only in the deferred request

  include TeamProps

  ACTIVITY_DAYS = 49

  # Nothing deferred: these are a dozen indexed queries over one person's own rows, about 15ms together, and a
  # deferred prop costs the browser another round trip to the server, 100-300ms for most people.
  def index
    render inertia: "Home/Index", props: { projects: projects, invites: pending_invites, stats: stats, xp: xp, goal: goal, activity: activity, reminder: reminder, huddle: huddle, boost: FlashBoost.props(current_user), ticket: -> { ticket }, flight_check: flight_check }
  end

  private

  def projects
    projects = Project.preload_teams(policy_scope(Project).recent.with_attached_banner.to_a, known: [ current_user ])
    ProjectSerializer.render(projects, **Project.journal_totals(projects), covers: Project.journal_covers(projects), viewer: current_user)
  end

  def stats
    minutes, count, missing, last_at = current_user.journals.kept.pick(
      Arel.sql("COALESCE(SUM(duration_minutes), 0), COUNT(*), COUNT(*) FILTER (WHERE duration_minutes IS NULL AND source <> 'transfer'), MAX(created_at)")
    )
    { minutes: minutes, journals: count, missing_hours: missing, last_journal_at: last_at }
  end

  # Where the person stands: XP and form, their team's week so far (Lulu's start on their first journal), and the
  # race between the teams this week, Monday to Sunday anywhere on Earth (Week.racing). The streak shows from the first
  # journal, or the switch to the team if that was later.
  def xp
    today = current_user.local_date
    week = team ? team.week(today) : Week.of(today)
    {
      total: current_user.xp, final_xp: Evolution::STAGE_XP.last, form: current_user.pet_form, next_stage_xp: current_user.next_stage_xp, progress: current_user.stage_progress,
      team: team&.name, multiplier: current_user.xp_multiplier.to_f, freezes: current_user.streak_freezes,
      rules: Team.rules,
      week: {
        start: week.start.iso8601, today: today.iso8601,
        days: team ? team.journal_days(week).map(&:iso8601) : [],
        since: team&.streak_since&.iso8601,
        totals: XpEntry.team_totals(Week.racing),
        race_finish: Week.racing.race_finish.iso8601
      }
    }
  end

  # Where their ticket claim stands (TicketClaim) and the approved XP they still owe, for someone who made one.
  def ticket
    return unless current_user.pet && Flipper.enabled?(TicketLine::FLAG, current_user) && (claim = current_user.ticket_claim)

    line = TicketLine.new(current_user)
    { status: claim.status, owed_xp: claim.owed_xp, approved: line.approved, waiting: line.waiting, finish: ShopBalance::QUALIFYING_XP, qualify_by: FlightCheck::QUALIFY_BY.iso8601 }
  end

  # The "Ping me on Slack to lock in" box (DayEndReminder), once they're past the onboarding: the ping only goes to
  # people on a team (DayEndReminderJob).
  def reminder
    return unless current_user.pet

    { on: current_user.day_end_reminder.present?, available: current_user.remindable?, hours_left: DayEndReminder::HOURS_LEFT }
  end

  # Where they stand for the flight check, only while it's the step waiting for them (ApplicationController#setup_props).
  def flight_check = (FlightCheck.new(current_user).props if setup_props&.dig(:step) == "flight_check")

  def goal = DailyGoal.for(current_user, team: team)&.as_json

  # The main huddle, where events run, or their team's while the main one is full.
  def huddle
    channel = Huddle.channel_for(current_user)
    { url: SlackHuddle.huddle_url(channel), team: channel.present? && channel != SlackHuddle.channel_id }
  end

  # One instance for both, so they share what it looks up.
  def team = @team ||= current_user.team

  # Minutes logged per day in the person's own timezone, oldest first.
  def activity
    Time.use_zone(current_user.timezone) do
      days = (ACTIVITY_DAYS - 1).days.ago.to_date..Date.current
      minutes = current_user.journals.kept.where(created_at: days.first.beginning_of_day..).pluck(:created_at, :duration_minutes)
        .each_with_object(Hash.new(0)) { |(at, mins), totals| totals[at.in_time_zone.to_date] += mins.to_i }

      days.map { |day| { date: day.iso8601, minutes: minutes[day] } }
    end
  end
end
