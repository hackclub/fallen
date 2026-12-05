require "test_helper"

# == Schema Information
# Schema version: 20261204300100
#
# Table name: repo_snapshots
#
#  id             :bigint           not null, primary key
#  bom_csv        :text
#  bom_import     :jsonb
#  bom_path       :string
#  branch         :string
#  commit_sha     :string
#  error          :text
#  fetched_at     :datetime
#  host           :string
#  readme         :text
#  readme_path    :string
#  status         :string           default("pending"), not null
#  tree           :jsonb            not null
#  tree_truncated :boolean          default(FALSE), not null
#  url            :string           not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  project_id     :bigint           not null
#  user_id        :bigint           not null
#
# Indexes
#
#  index_repo_snapshots_on_project_id  (project_id)
#  index_repo_snapshots_on_user_id     (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (project_id => projects.id)
#  fk_rails_...  (user_id => users.id)
#
class RepoSnapshotTest < ActiveSupport::TestCase
  test "a read that breaks on our side still fails the check, so the popup hears back" do
    project = projects(:station)
    snapshot = RepoSnapshot.create!(project:, user: project.user, url: "https://github.com/someone/thing")
    data = GitRemote::Snapshot.new(url: snapshot.url, host: "github.com", branch: "main", commit_sha: "a" * 40, tree: [], tree_truncated: false,
      readme_path: "README.md", readme: "a\0b", bom_path: nil, bom_csv: nil)

    stub_method(GitRemote, :snapshot, data) { snapshot.fetch! }

    assert snapshot.reload.failed?
    assert_match "Try again", snapshot.error
  end
end
