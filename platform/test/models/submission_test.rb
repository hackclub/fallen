require "test_helper"

# == Schema Information
#
# Table name: submissions
#
#  id                        :bigint           not null, primary key
#  ai_generated              :boolean          default(FALSE), not null
#  ai_usage                  :text
#  approved_cents            :integer
#  bom_csv                   :text
#  bumped_at                 :datetime
#  checks                    :jsonb            not null
#  claim_expires_at          :datetime
#  commit_sha                :string
#  copy_check                :jsonb
#  copy_check_cleared_at     :datetime
#  decided_at                :datetime
#  feedback                  :text
#  flag_reason               :text
#  flagged_at                :datetime
#  internal_deflated_minutes :integer
#  internal_reason           :text
#  journals_until            :datetime
#  kind                      :string           default("design"), not null
#  lock_version              :integer          default(0), not null
#  made_with                 :string           default([]), not null, is an Array
#  note                      :text
#  proposed_at               :datetime
#  proposed_review           :jsonb
#  repo_url                  :string           not null
#  requested_cents           :integer          default(0), not null
#  review_draft              :jsonb
#  review_draft_at           :datetime
#  rubric                    :jsonb            not null
#  sent_back_at              :datetime
#  status                    :string           default("pending"), not null
#  used_ai                   :boolean          default(FALSE), not null
#  ysws_airtable_ids         :jsonb            not null
#  created_at                :datetime         not null
#  updated_at                :datetime         not null
#  claimed_by_id             :bigint
#  copy_check_cleared_by_id  :bigint
#  project_id                :bigint           not null
#  proposed_by_id            :bigint
#  repo_snapshot_id          :bigint
#  review_draft_by_id        :bigint
#  reviewer_id               :bigint
#  sent_back_by_id           :bigint
#  sent_back_to_id           :bigint
#  signed_off_by_id          :bigint
#  user_id                   :bigint           not null
#
# Indexes
#
#  index_submissions_on_bumped_at                 (bumped_at)
#  index_submissions_on_claimed_by_id             (claimed_by_id)
#  index_submissions_on_copy_check_cleared_by_id  (copy_check_cleared_by_id)
#  index_submissions_on_project_id                (project_id)
#  index_submissions_on_proposed_at               (proposed_at)
#  index_submissions_on_proposed_by_id            (proposed_by_id)
#  index_submissions_on_repo_snapshot_id          (repo_snapshot_id)
#  index_submissions_on_review_draft_by_id        (review_draft_by_id)
#  index_submissions_on_reviewer_id               (reviewer_id)
#  index_submissions_on_sent_back_by_id           (sent_back_by_id)
#  index_submissions_on_sent_back_to_id           (sent_back_to_id)
#  index_submissions_on_signed_off_by_id          (signed_off_by_id)
#  index_submissions_on_status_and_created_at     (status,created_at)
#  index_submissions_on_user_id                   (user_id)
#  index_submissions_one_pending_per_project      (project_id) UNIQUE WHERE ((status)::text = 'pending'::text)
#
# Foreign Keys
#
#  fk_rails_...  (claimed_by_id => users.id)
#  fk_rails_...  (copy_check_cleared_by_id => users.id)
#  fk_rails_...  (project_id => projects.id)
#  fk_rails_...  (proposed_by_id => users.id)
#  fk_rails_...  (repo_snapshot_id => repo_snapshots.id)
#  fk_rails_...  (review_draft_by_id => users.id)
#  fk_rails_...  (reviewer_id => users.id)
#  fk_rails_...  (sent_back_by_id => users.id)
#  fk_rails_...  (sent_back_to_id => users.id)
#  fk_rails_...  (signed_off_by_id => users.id)
#  fk_rails_...  (user_id => users.id)
#
class SubmissionTest < ActiveSupport::TestCase
  include FixtureHelper

  test "submitting freezes what was sent and runs the checks" do
    submission = submit_design(projects(:station))

    assert submission.persisted?, submission.errors.full_messages.to_sentence
    assert submission.pending?
    assert_equal "a" * 40, submission.commit_sha
    assert_equal 700, submission.requested_cents
    assert_equal %w[RP2040 Shipping], submission.bom_items.map(&:name)
    assert_equal 1, submission.screenshots.count
    assert_includes submission.checks.map { it["key"] }, "pcb_source"
    refute SubmissionChecks.blocking?(submission.checks)
  end

  test "a built project can ask for funding like a design can" do
    submission = submit_design(projects(:station), built: "1")

    assert submission.persisted?, submission.errors.full_messages.to_sentence
    assert submission.build?
    assert_equal 700, submission.requested_cents
    assert submission.asks_funding?
  end

  test "a project asking for no funding keeps no parts list, built or not" do
    submission = submit_design(projects(:station), funding: "0")

    assert submission.persisted?, submission.errors.full_messages.to_sentence
    refute submission.build?
    refute submission.asks_funding?
    assert_empty submission.bom_items
    assert_nil submission.bom_csv
    refute submission.checks.any? { it["key"].start_with?("bom") || it["key"] == "repo_bom" }
  end

  test "someone who used AI says what for, and someone who didn't keeps no description" do
    refute submit_design(projects(:station), used_ai: "1", ai_usage: "  ").persisted?

    submission = submit_design(projects(:station), used_ai: "1", ai_usage: " Debugging the I2C bus ")
    assert submission.persisted?, submission.errors.full_messages.to_sentence
    assert_equal [ true, "Debugging the I2C bus" ], [ submission.used_ai, submission.ai_usage ]

    submission.withdraw!
    submission = submit_design(projects(:station), used_ai: "0", ai_usage: "left over in the box")
    assert_equal [ false, nil ], [ submission.used_ai, submission.ai_usage ]
  end

  test "a failed check, a stale repository check, or a second submission is refused" do
    project = projects(:station)
    project.journals.kept.needing_hours.update_all(duration_minutes: 30)
    snapshot = read_snapshot(project)

    failing = Submission.submit(project:, user: project.user, snapshot:, note: nil, items: bom_rows, screenshots: [])
    refute failing.persisted?
    assert_match "screenshot", failing.errors[:checks].join
    assert_match(/step/i, failing.errors[:checks].join)

    snapshot.update!(fetched_at: 3.hours.ago)
    stale = Submission.submit(project:, user: project.user, snapshot:, note: nil, items: bom_rows, screenshots: [])
    assert stale.errors[:repo_url].any?

    assert submit_design(project).persisted?
    again = submit_design(project)
    assert_match "already waiting", again.errors[:base].join
  end

  test "only the team submits, and a resubmission says what changed" do
    project = projects(:station)
    outsider = Submission.submit(project:, user: users(:newcomer), snapshot: read_snapshot(project), note: nil, items: bom_rows, screenshots: [])
    assert_match "Only people on the team", outsider.errors[:base].join

    first = submit_design(project)
    first.update!(status: "returned")
    second = submit_design(project)
    assert_match "what you changed", second.errors[:note].join
  end

  test "the repo decides what's needed: STLs need STEP and CAD source however it's ticked" do
    project = projects(:station)
    snapshot = read_snapshot(project)
    snapshot.update!(tree: %w[README.md case.stl].map { { "path" => it, "type" => "blob" } })
    checks = SubmissionChecks.new(project:, snapshot:, without: %w[pcb cad], screenshots: 1, items: []).run.index_by { it["key"] }

    assert_equal [ "fail", "fail" ], checks.values_at("step", "cad_source").pluck("status")
    assert_nil checks["step"]["waive"]
    assert_equal "warn", checks["no_pcb"]["status"]
    refute checks.key?("pcb_source")
  end

  test "an EasyEDA Pro project counts as PCB source" do
    project = projects(:station)
    snapshot = read_snapshot(project)
    snapshot.update!(tree: [ "README.md", "pcb/eda project/ProPrj_lilfish.epro2", "pcb/gerber/Gerber_PCB.zip" ].map { { "path" => it, "type" => "blob" } })
    checks = SubmissionChecks.new(project:, snapshot:, without: %w[cad], screenshots: 1, items: []).run.index_by { it["key"] }

    assert_equal "pass", checks["pcb_source"]["status"]
  end

  test "a STEP of the board doesn't make a PCB project need CAD source" do
    project = projects(:station)
    snapshot = read_snapshot(project)
    snapshot.update!(tree: [ "README.md", "hw/board.kicad_pcb", "hw/board.step", "hw/gerbers.zip" ].map { { "path" => it, "type" => "blob" } })
    run = ->(without) { SubmissionChecks.new(project:, snapshot:, without:, screenshots: 1, items: []) }

    assert_equal "cad", run.([]).run.index_by { it["key"] }["cad_source"]["waive"]
    checker = run.(%w[cad])
    checks = checker.run.index_by { it["key"] }
    refute checks.key?("cad_source")
    assert_equal "warn", checks["no_cad"]["status"]
    assert_equal %w[pcb], checker.made_with

    snapshot.update!(tree: [ "README.md", "case.step" ].map { { "path" => it, "type" => "blob" } })
    assert_nil run.([]).run.index_by { it["key"] }["cad_source"]["waive"]
  end

  test "a repo with no design files needs them unless the person ticks they don't have one, and not both" do
    project = projects(:station)
    snapshot = read_snapshot(project)
    snapshot.update!(tree: [ { "path" => "README.md", "type" => "blob" } ])
    run = ->(without) { SubmissionChecks.new(project:, snapshot:, without:, screenshots: 1, items: []).run.index_by { it["key"] } }

    checks = run.([])
    assert_equal [ "pcb", "cad", "cad" ], checks.values_at("pcb_source", "step", "cad_source").pluck("waive")

    checks = run.(%w[pcb])
    refute checks.key?("pcb_source")
    assert_equal "warn", checks["no_pcb"]["status"]
    assert_equal "fail", checks["step"]["status"]

    assert_equal "fail", run.(%w[pcb cad])["design_files"]["status"]
  end

  test "what the project has is kept from the repo and the ticks" do
    submission = submit_design(projects(:station))

    assert_equal %w[pcb], submission.made_with
    assert_equal "warn", submission.checks.find { it["key"] == "no_cad" }["status"]
  end

  test "rechecking a waiting submission reads its repo again and keeps the other checks" do
    submission = submit_design(projects(:station))
    submission.update_columns(checks: submission.checks.reject { it["key"].in?(SubmissionChecks::REPO_KEYS) }, made_with: [])
    submission.repo_snapshot.update!(fetched_at: 1.day.ago)
    submission.recheck_repo!

    keys = submission.reload.checks.pluck("key")
    assert_includes keys, "pcb_source"
    assert_includes keys, "journals"
    assert_not_includes keys, "step"
    assert_not_includes keys, "no_cad"
    assert_equal %w[pcb], submission.made_with
  end

  test "an empty bom.csv in the repo is a warning, not a pass" do
    project = projects(:station)
    project.journals.kept.needing_hours.update_all(duration_minutes: 30)
    snapshot = read_snapshot(project)
    snapshot.update!(bom_csv: "")
    check = SubmissionChecks.new(project:, snapshot:, without: %w[cad], screenshots: 1, items: bom_rows.map { BomItem.new(it) }).run.find { it["key"] == "repo_bom" }

    assert_equal "warn", check["status"]
    assert_match "is empty", check["detail"]
  end

  test "a project with no journal hours fails with a link to the start-here docs, sent without the link brackets" do
    project = projects(:station)
    project.journals.kept.update_all(discarded_at: Time.current)
    check = SubmissionChecks.new(project:, snapshot: read_snapshot(project), without: %w[cad], screenshots: 1, items: bom_rows.map { BomItem.new(it) }).run.find { it["key"] == "journals" }

    assert_equal [ "fail", "start-here" ], check.values_at("status", "doc")
    assert_match "[here]", check["detail"]

    refused = submit_design(project)
    assert_match "Learn more here!", refused.errors[:checks].join
    assert_no_match(/\[|\]/, refused.errors[:checks].join)
  end

  test "a bad parts list is refused row by row" do
    project = projects(:station)
    project.journals.kept.needing_hours.update_all(duration_minutes: 30)
    items = [ { kind: "part", name: "", quantity: 1, total_cents: 100, link: "javascript:alert(1)" } ]
    submission = Submission.submit(project:, user: project.user, snapshot: read_snapshot(project), note: nil, items:, screenshots: [], funding: true)

    assert_match "row 1", submission.errors[:bom_items].join
  end

  test "screenshots must be uploaded by the team" do
    project = projects(:station)
    stranger = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("png"), filename: "x.png", content_type: "image/png", metadata: { Journal::UPLOADER_KEY => users(:newcomer).id })
    project.journals.kept.needing_hours.update_all(duration_minutes: 30)
    submission = Submission.submit(project:, user: project.user, snapshot: read_snapshot(project), note: nil, items: bom_rows, screenshots: [ stranger.signed_id ], without: %w[cad])

    assert_match "uploaded for this project", submission.errors[:screenshots].join
  end

  test "taking it back while it waits" do
    submission = submit_design(projects(:station))
    submission.withdraw!

    assert submission.withdrawn?
    assert_nil Submission.latest_for(projects(:station))
    assert_raises(ActiveRecord::RecordInvalid) { submission.withdraw! }
  end

  test "journals can't move out of a project waiting for review" do
    project = projects(:station)
    submit_design(project)
    project.memberships.create!(user: users(:admin))
    journal = journals(:first)

    refute journal.move_to(projects(:unlinked))
    assert_match "waiting for review", journal.errors[:base].join
  end

  test "journals stay put once a design review has been decided, even a return that kept no call on them" do
    project = projects(:station)
    submission = submit_design(project)
    submission.update_columns(status: "returned", decided_at: Time.current)
    project.memberships.create!(user: users(:admin))
    journal = journals(:first)

    refute journal.move_to(projects(:unlinked))
    assert_match "design review has looked", journal.errors[:base].join
  end
end
