# frozen_string_literal: true

# What someone needs to qualify for the trip, unless staff granted it (TicketGrant, which brings the line to 0): an approved project (a design or build a reviewer approved) and their
# line in XP, approved or not. The line is Evolution::ON_TRACK_XP, brought down by the XP reviewers took off their
# journals for honest reasons (FORGIVEN_REASONS), to FLOOR at most, so a review that cuts time can't take back a ticket
# they had reached. Qualifying doesn't move the finish: ShopBalance::QUALIFYING_XP approved XP is still due by
# FlightCheck::QUALIFY_BY, and the balance only starts past it. `approved` is the XP an approved submission covers
# (ShopBalance's split), or none before they have an approved project; `waiting` is the rest.
class TicketLine
  FLAG = :ticket_line
  FLOOR = 600
  # Cuts from estimating badly or writing too little. Padding, AI writing and work on something else aren't forgiven.
  FORGIVEN_REASONS = [ "More time than the journal shows", "Tutorials or research only", "Idle or AFK time" ].freeze

  attr_reader :user

  def initialize(user, balance: ShopBalance.new(user))
    @user = user
    @balance = balance
  end

  def approved = approved_project? ? user.xp - @balance.waiting_xp : 0
  def waiting = user.xp - approved
  def forgiven = [ cut_xp, Evolution::ON_TRACK_XP - FLOOR ].min
  def line = grant ? 0 : Evolution::ON_TRACK_XP - forgiven
  def qualified? = grant.present? || (user.xp >= line && approved_project?)

  # Staff letting them qualify without the XP or an approved project (TicketGrant).
  def grant
    return @grant if defined?(@grant)

    @grant = TicketGrant.find_by(user:)
  end

  # A design or build of a project they've journaled on, approved by a reviewer (TicketStandings counts it the same way).
  def approved_project?
    return @approved_project if defined?(@approved_project)

    @approved_project = Submission.approved.exists?(project_id: Journal.kept.where(user:).select(:project_id))
  end

  def as_json(*)
    { approved:, waiting:, line:, start: Evolution::ON_TRACK_XP, forgiven:, finish: ShopBalance::QUALIFYING_XP, qualified: qualified?, approved_project: approved_project?, granted: grant.present? }
  end

  private

  # The XP each journal lost to the last review of it in an approved submission, which is what its XP follows, when
  # that review's reason is forgiven, at the multiplier the journal earned with.
  def cut_xp
    @cut_xp ||= Journal.connection.select_rows(Journal.sanitize_sql_array([ <<~SQL.squish, user.id, FORGIVEN_REASONS ]))
      SELECT journals.duration_minutes, review.approved_minutes, COALESCE(xp_entries.multiplier, 1)
      FROM journals
      JOIN LATERAL (
        SELECT journal_reviews.approved_minutes, journal_reviews.reason FROM journal_reviews
        JOIN submissions ON submissions.id = journal_reviews.submission_id AND submissions.status = 'approved'
        WHERE journal_reviews.journal_id = journals.id ORDER BY journal_reviews.created_at DESC, journal_reviews.id DESC LIMIT 1
      ) review ON true
      JOIN xp_entries ON xp_entries.source_type = 'Journal' AND xp_entries.source_id = journals.id AND xp_entries.kind = 'journal'
      WHERE journals.user_id = ? AND journals.discarded_at IS NULL AND review.reason IN (?)
        AND review.approved_minutes < journals.duration_minutes
    SQL
      .sum do |logged, kept, multiplier|
        multiplier = multiplier.to_d
        XpEntry.journal_xp(logged, multiplier) - (kept.zero? ? 0 : XpEntry.journal_xp(kept, multiplier))
      end
  end
end
