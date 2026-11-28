# How many design reviews (Submission) each reviewer has made, for /admin/reviewers: decisions credited to them, all
# time, over the last RECENT and the last LATELY, when they last decided one, and how many of theirs are waiting for an
# admin to sign off. Two grouped queries however many reviews there are, and one for the reviewers; the rows are one
# per reviewer, so staff-sized.
module ReviewerStats
  RECENT = 7.days
  LATELY = 3.days

  # The reviewers with any of it, busiest first, and their counts by integer id for the serializer.
  def self.reviewers(now: Time.current)
    reviews = Submission.decided.where.not(reviewer_id: nil).group(:reviewer_id)
      .pluck(:reviewer_id, Arel.sql("COUNT(*)"), since(now - RECENT), since(now - LATELY), Arel.sql("MAX(decided_at)"))
      .to_h { |id, all, recent, lately, last| [ id, { "all" => all, "recent" => recent, "lately" => lately, "last_at" => last&.iso8601 } ] }
    waiting = Submission.awaiting_sign_off.where.not(proposed_by_id: nil).group(:proposed_by_id).count
    users = User.where(id: reviews.keys | waiting.keys).to_a
      .sort_by { |user| [ -reviews.dig(user.id, "all").to_i, user.display_name.to_s ] }
    [ users, { reviews:, waiting: } ]
  end

  def self.since(time) = Arel.sql(ActiveRecord::Base.sanitize_sql_array([ "COUNT(*) FILTER (WHERE decided_at >= ?)", time ]))
  private_class_method :since
end
