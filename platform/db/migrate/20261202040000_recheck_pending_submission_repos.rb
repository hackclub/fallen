# Submissions sent after the "What does your project have?" picker was dropped (99a52c6) were never checked for
# PCB source, STEP or CAD files. Check the ones still waiting so reviewers see what's missing.
class RecheckPendingSubmissionRepos < ActiveRecord::Migration[8.1]
  def up
    Submission.pending.includes(:project, :repo_snapshot).find_each(&:recheck_repo!)
  end

  def down; end
end
