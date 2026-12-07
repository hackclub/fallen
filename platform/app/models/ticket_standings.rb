# frozen_string_literal: true

# Where everyone near their TicketLine stands, in SQL over users, for /admin/tickets: their XP and how much of it is
# approved, their own line, and from those whether they've qualified (the line and an approved project), would once a
# submission waiting for review is approved, have the XP but nothing submitted, or are close; with their ticket claim
# and flight check answer.
# The same sums as ShopBalance and TicketLine, for everyone in one query instead of a few per person.
module TicketStandings
  TABS = %w[qualified waiting not_submitted close claimed owing].freeze
  # Approved claims still short of the final stage's approved XP, or of the build they promised.
  OWING = "users.claim_status = 'approved' AND (users.approved_xp < #{ShopBalance::QUALIFYING_XP.to_i} OR (users.claim_build AND NOT users.built))"
  # Close: within this of their line, counting XP waiting on review.
  CLOSE_XP = 100
  STANDINGS = %w[qualified waiting not_submitted close below].freeze

  module_function

  # People on a team within reach of the lowest line or granted a ticket (TicketGrant, `grant_memo`), with `waiting_xp`, `cut_xp`, `approved_project`,
  # `approved_xp`, `ticket_line`, `standing`, `claim_status`, `claim_owed_xp`, `claim_build`, `flight_answer` and
  # `pending_submission` and `built` to filter, order and show like columns. Each layer is spelled out as `users.*` because
  # User's ignored_columns otherwise make Rails list only its own columns, dropping them.
  def people(scope = User.on_a_team)
    raw = scope.where("users.xp >= ? OR EXISTS (SELECT 1 FROM ticket_grants WHERE ticket_grants.user_id = users.id)", TicketLine::FLOOR - CLOSE_XP).select("users.*", Arel.sql(raw_columns))
    lined = User.from(raw, :users).select("users.*", Arel.sql(lined_columns))
    stood = User.from(lined, :users).select("users.*", Arel.sql(standing_sql).as("standing"))
    User.from(stood, :users).select("users.*")
  end

  def tab(people, tab)
    case tab
    when "claimed" then people.where(claim_status: %w[pending approved]).order(approved_xp: :desc, id: :asc)
    when "owing" then people.where(OWING).order(approved_xp: :asc, id: :asc)
    # Most XP first: approving any of their submissions qualifies them.
    when "waiting" then people.where(standing: "waiting").order(xp: :desc, id: :asc)
    else people.where(standing: tab).order(approved_xp: :desc, id: :asc)
    end
  end

  # Every tile in one query.
  def summary(people)
    counts = {
      qualified: "standing = 'qualified'",
      waiting: "standing = 'waiting'",
      not_submitted: "standing = 'not_submitted'",
      close: "standing = 'close'",
      unclaimed: "standing = 'qualified' AND claim_status IS NULL",
      claims: "claim_status IN ('pending', 'approved')",
      claims_pending: "claim_status = 'pending'",
      claims_approved: "claim_status = 'approved'",
      owing: OWING,
      lowered: "standing = 'qualified' AND grant_memo IS NULL AND ticket_line < #{Evolution::ON_TRACK_XP.to_i}"
    }
    counts.keys.zip(people.unscope(:order).pick(*counts.values.map { Arel.sql("COUNT(*) FILTER (WHERE #{it})") })).to_h
  end

  def covered_sql
    <<~SQL.squish
      COALESCE(journals.created_at <= (
        SELECT MAX(COALESCE(submissions.journals_until, submissions.created_at)) FROM submissions
        WHERE submissions.project_id = journals.project_id AND submissions.status = 'approved'
      ), false)
    SQL
  end

  # Their journal XP no approved submission covers yet (ShopBalance#waiting_xp).
  def waiting_sql
    <<~SQL.squish
      (SELECT COALESCE(SUM(xp_entries.amount), 0) FROM xp_entries
       LEFT JOIN journals ON journals.id = xp_entries.source_id AND xp_entries.source_type = 'Journal' AND journals.discarded_at IS NULL
       WHERE xp_entries.user_id = users.id AND xp_entries.kind = 'journal' AND xp_entries.discarded_at IS NULL
         AND NOT #{covered_sql})
    SQL
  end

  # XpEntry.journal_xp for `minutes` at the journal's multiplier.
  def entry_xp_sql(minutes) = "GREATEST(ROUND(#{minutes} * #{XpEntry::PER_HOUR.to_i} / 60.0 * COALESCE(xp_entries.multiplier, 1)), 1)"

  # TicketLine#cut_xp for everyone.
  def cut_sql
    reasons = TicketLine::FORGIVEN_REASONS.map { User.connection.quote(it) }.join(", ")
    <<~SQL.squish
      (SELECT COALESCE(SUM(#{entry_xp_sql("journals.duration_minutes")} -
         CASE WHEN review.approved_minutes = 0 THEN 0 ELSE #{entry_xp_sql("review.approved_minutes")} END), 0)
       FROM journals
       JOIN LATERAL (
         SELECT journal_reviews.approved_minutes, journal_reviews.reason FROM journal_reviews
         JOIN submissions ON submissions.id = journal_reviews.submission_id AND submissions.status = 'approved'
         WHERE journal_reviews.journal_id = journals.id ORDER BY journal_reviews.created_at DESC, journal_reviews.id DESC LIMIT 1
       ) review ON true
       JOIN xp_entries ON xp_entries.source_type = 'Journal' AND xp_entries.source_id = journals.id AND xp_entries.kind = 'journal'
       WHERE journals.user_id = users.id AND journals.discarded_at IS NULL AND review.reason IN (#{reasons})
         AND review.approved_minutes < journals.duration_minutes)
    SQL
  end

  def raw_columns
    claim = "FROM ticket_claims WHERE ticket_claims.user_id = users.id"
    [
      "(#{waiting_sql})::integer AS waiting_xp",
      "(#{cut_sql})::integer AS cut_xp",
      "(SELECT status #{claim}) AS claim_status",
      "(SELECT owed_xp #{claim}) AS claim_owed_xp",
      "(SELECT promised_build #{claim}) AS claim_build",
      "(SELECT memo FROM ticket_grants WHERE ticket_grants.user_id = users.id) AS grant_memo",
      "(SELECT answer FROM flight_check_answers WHERE flight_check_answers.user_id = users.id ORDER BY created_at DESC, id DESC LIMIT 1) AS flight_answer",
      "EXISTS (SELECT 1 FROM submissions JOIN journals ON journals.project_id = submissions.project_id
       WHERE journals.user_id = users.id AND journals.discarded_at IS NULL AND submissions.status = 'pending') AS pending_submission",
      "EXISTS (SELECT 1 FROM submissions JOIN journals ON journals.project_id = submissions.project_id
       WHERE journals.user_id = users.id AND journals.discarded_at IS NULL AND submissions.status = 'approved') AS approved_project",
      "EXISTS (SELECT 1 FROM submissions JOIN journals ON journals.project_id = submissions.project_id
       WHERE journals.user_id = users.id AND submissions.status = 'approved' AND submissions.kind = 'build') AS built"
    ].join(", ")
  end

  def lined_columns
    start = Evolution::ON_TRACK_XP.to_i
    "(CASE WHEN users.approved_project THEN users.xp - users.waiting_xp ELSE 0 END) AS approved_xp, (CASE WHEN users.grant_memo IS NOT NULL THEN 0 ELSE #{start} - LEAST(users.cut_xp, #{start - TicketLine::FLOOR.to_i}) END) AS ticket_line"
  end

  def standing_sql
    <<~SQL.squish
      CASE WHEN users.grant_memo IS NOT NULL OR (users.xp >= users.ticket_line AND users.approved_project) THEN 'qualified'
           WHEN users.xp >= users.ticket_line AND users.pending_submission THEN 'waiting'
           WHEN users.xp >= users.ticket_line THEN 'not_submitted'
           WHEN users.xp >= users.ticket_line - #{CLOSE_XP.to_i} THEN 'close'
           ELSE 'below' END
    SQL
  end
end
