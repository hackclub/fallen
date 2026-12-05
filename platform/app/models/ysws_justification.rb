# frozen_string_literal: true

# The machine-written part of an approved design's hours justification for the YSWS Project Submission table
# (YswsSubmission's "Machine Justification"): how the time was logged and reviewed, every journal with its hours, what
# was cut and why, and who signed it off. It ends on the line that leads into the part staff write by hand in Airtable
# ("Manual Justification": why the hours fit Unified, and similar projects there).
module YswsJustification
  module_function

  # `names` is everyone with a row for this design, first name by user id, the submitter first. On a team each person's
  # row covers only their own journals, says who else built it, and how much the whole project lost to deflation.
  def render(submission, person:, names:, minutes:, commits: Github.commit_range(submission.repo_url, submission.commit_sha))
    project = submission.project
    journals = SubmissionReview.journals_for(submission).order(:created_at).includes(:lapse_timelapses).to_a
    calls = submission.journal_reviews.index_by(&:journal_id)
    everyone = journals.map { |journal| Row.new(journal, calls[journal.id]&.approved_minutes || journal.reviewed_minutes || journal.duration_minutes) }
    rows = everyone.select { it.journal.user_id == person.id }
    first_name = names.fetch(person.id)
    team = names.size > 1
    claimed = rows.sum { it.journal.duration_minutes }
    approved = rows.sum(&:approved)
    cut = rows.reject { it.approved == it.journal.duration_minutes }
    internal = rows.sum { it.journal.reviewed_minutes || it.journal.duration_minutes } - minutes
    project_cut = everyone.sum { it.journal.duration_minutes - it.approved } + submission.internal_deflated_minutes.to_i
    timelapsed = rows.count { it.timelapses.any? }
    since = submission.journals_since
    returns = project.submissions.where(status: "returned").where(created_at: (since || Time.at(0))...submission.created_at).count
    earlier = project.submissions.approved.where(created_at: ...submission.created_at).order(:created_at).last
    signer = submission.signed_off_by || submission.reviewer
    second = signer && submission.reviewer && signer != submission.reviewer
    submitter = names[submission.user_id] || submission.user.display_name.split.first

    [
      if earlier && submission.build?
        "This is the build submission of \"#{project.title}\" for Fallen, submitted on #{moment(submission.created_at)}, this project is built. " \
          "Its design was approved on #{moment(earlier.decided_at)} in an earlier submission, and only the journals logged after that are counted here."
      elsif submission.build?
        "This is the submission of \"#{project.title}\" for Fallen, submitted on #{moment(submission.created_at)}, this project is built."
      elsif earlier
        "This is a later design submission of \"#{project.title}\" for Fallen, submitted on #{moment(submission.created_at)}. " \
          "An earlier version of the design was approved on #{moment(earlier.decided_at)}, and only the journals logged after that are counted here."
      else
        "This is the design submission of \"#{project.title}\" for Fallen, submitted on #{moment(submission.created_at)}."
      end,
      ("It was sent back #{returns} #{"time".pluralize(returns)} for changes before this version." if returns.positive?),
      ("#{project.title} was built by a team of #{names.size}: #{names.values.to_sentence}. This submission only covers #{first_name}'s work." if team),
      [
        "#{first_name} logged their time in #{rows.size} #{"journal".pluralize(rows.size)}#{" between #{day(rows.first.journal.created_at)} and #{day(rows.last.journal.created_at)}" if rows.any?}, #{hours(claimed)} in total.",
        ("#{timelapsed} of those journals #{timelapsed == 1 ? "has a Lapse timelapse, which was" : "have a Lapse timelapse, each of which was"} audited thoroughly." if timelapsed.positive?),
        commits ? "The repository has commits from #{day(commits.first)} to #{day(commits.last)}: #{commits_url(submission.repo_url)}" : "The repository: #{submission.repo_url}"
      ].compact.join(" "),
      [
        "It was approved on #{moment(submission.decided_at)} by #{submission.reviewer&.display_name || "a reviewer"}, who read, audited and inspected every single journal against the repo and our journaling rules (#{url_helpers.docs_url(page: "journaling", host:)}), and checked the #{submission.build? ? "project against what a finished project needs" : "design against what a finished, buildable project needs"} (#{url_helpers.docs_url(page: "submitting", host:)}).",
        ("It then went through a second sign-off by #{signer.display_name}." if second)
      ].compact.join(" "),
      "What was built:\n#{project.description.to_s.strip.presence || project.title}",
      "Journals:\n#{rows.map { journal_line(project, it) }.join("\n")}",
      [
        "#{hours(claimed)} logged, #{hours(approved)} approved.",
        ("#{hours(claimed - approved)} was deflated:\n#{cut.map { deflation_line(project, it, calls[it.journal.id]) }.join("\n")}" if cut.any?),
        ("On top of that, an internal deflation of #{hours(internal)} brings the reported total to #{hours(minutes)}." if internal.positive?),
        ("Additionally, out of the entire project, #{hours(project_cut)} was deflated." if team && project_cut.positive?)
      ].compact.join("\n"),
      (ai_line(submission, team ? "When #{submitter} submitted the project on behalf of their team, they" : first_name) if submission.used_ai? && submission.ai_usage.present?),
      "The full review, journals and timelapses: #{url_helpers.review_submission_url(submission, host:)}",
      "This is signed off by Fallen staff member #{signer&.display_name.to_s.split.first || "a reviewer"}, and this is why they think #{hours(minutes).delete_suffix("h")} hours are appropriate for Unified:"
    ].compact.join("\n\n")
  end

  Row = Struct.new(:journal, :approved) do
    def timelapses = journal.lapse_timelapses.map(&:url).presence || [ journal.lapse_url ].compact_blank
  end

  def ai_line(submission, who) = "#{who} said they used AI for: #{submission.ai_usage.strip}\nOur reviewers read their declaration and agreed that it is faithful."

  def journal_line(project, row)
    journal = row.journal
    time = if journal.duration_minutes.to_i.zero? then "no time logged"
    elsif row.approved == journal.duration_minutes then "#{hours(row.approved)} approved in full"
    else "#{hours(journal.duration_minutes)} claimed, #{hours(row.approved)} approved"
    end
    lapse = ", timelapse: #{row.timelapses.join(", ")}" if row.timelapses.any?
    "- #{day(journal.created_at)}: #{journal_url(project, journal)} (#{time}#{lapse})"
  end

  def deflation_line(project, row, call)
    note = call&.note.to_s.strip.presence
    reason = call&.reason unless call&.reason == "Other" && note
    why = [ reason, note ].compact.join(": ").presence || "No reason recorded."
    "- #{day(row.journal.created_at)}: #{journal_url(project, row.journal)}, #{hours(row.journal.duration_minutes)} to #{hours(row.approved)}. #{why}"
  end

  def journal_url(project, journal) = "#{url_helpers.project_url(project, host:)}#journal-#{journal.public_id}"
  # Under 6 minutes would round to 0h, so it's given in minutes.
  def hours(minutes) = minutes.to_i.between?(1, 5) ? "#{minutes} min" : "#{(minutes.to_i / 60.0).round(1).to_s.delete_suffix(".0")}h"
  def day(time) = time.utc.strftime("%b %-d, %Y")
  def moment(time) = time ? time.utc.strftime("%B %-d, %Y at %H:%M UTC") : "an unknown date"
  def commits_url(repo_url) = "#{repo_url.to_s.delete_suffix("/").delete_suffix(".git")}/commits"
  def host = ENV.fetch("APP_URL", "http://localhost:3000")
  def url_helpers = Rails.application.routes.url_helpers
end
