# Submissions sent in already built are builds (Submission::KINDS), not designs.
class BackfillBuildSubmissions < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def up
    safety_assured { execute "UPDATE submissions SET kind = 'build' WHERE already_built AND kind = 'design'" }
  end

  def down
    safety_assured { execute "UPDATE submissions SET kind = 'design' WHERE already_built AND kind = 'build'" }
  end
end
