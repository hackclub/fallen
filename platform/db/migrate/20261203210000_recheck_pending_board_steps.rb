# A STEP exported from an EDA tool used to make a PCB-only project need CAD source. Check the waiting ones again.
class RecheckPendingBoardSteps < ActiveRecord::Migration[8.1]
  def up
    Submission.pending.includes(:project, :repo_snapshot).find_each(&:recheck_repo!)
  end

  def down; end
end
