require "test_helper"

class SubmissionsTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    sign_in_as users(:member)
    Flipper.enable(SubmissionsController::FLAG)
    projects(:station).journals.kept.needing_hours.update_all(duration_minutes: 30)
  end

  def params_for(snapshot, blob)
    { submission: { snapshot_id: snapshot.public_id, without: %w[cad], note: "", screenshots: [ blob.signed_id ], funding: "1", items: bom_rows } }
  end

  def upload = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("png"), filename: "r.png", content_type: "image/png", metadata: { Journal::UPLOADER_KEY => users(:member).id })

  test "the project page offers it, and submitting puts it in the queue" do
    props = inertia_props(project_path(projects(:station)), "Projects/Show")
    assert props["can"]["submit"]
    assert_nil props["submission"]

    post project_submissions_path(projects(:station)), params: params_for(read_snapshot(projects(:station)), upload)
    assert_redirected_to project_path(projects(:station))

    props = inertia_props(project_path(projects(:station)), "Projects/Show")
    assert_equal [ "pending", 700 ], props["submission"].values_at("status", "requested_cents")
    refute props["can"]["submit"]
    assert props["can"]["withdraw"]
    refute props["submission"].key?("internal_reason"), "reviewers' notes stay on the review side"
  end

  test "an approved design opens the popup again, for its build or a revised design, which can ask for more parts" do
    post project_submissions_path(projects(:station)), params: params_for(read_snapshot(projects(:station)), upload)
    design = Submission.last
    design.update_columns(status: "approved", decided_at: Time.current)
    props = inertia_props(project_path(projects(:station)), "Projects/Show")
    assert props["can"]["submit"]
    assert props["design_approved"]
    refute props["funded_before"], "the design wasn't funded"
    design.update_columns(approved_cents: 700)
    assert inertia_props(project_path(projects(:station)), "Projects/Show")["funded_before"]

    travel 1.minute
    journal = projects(:station).journals.build(user: users(:member), body: "Soldered it", duration_minutes: 60, source: "web")
    journal.save!(validate: false)
    params = params_for(read_snapshot(projects(:station)), upload)
    params[:submission][:built] = "1"
    post project_submissions_path(projects(:station)), params: params
    props = inertia_props(project_path(projects(:station)), "Projects/Show")
    assert_equal [ "pending", "build", 700 ], props["submission"].values_at("status", "kind", "requested_cents")
    refute props["can"]["submit"]
  end

  test "with Hack Club Auth on, the popup asks for the address first and sending waits for it" do
    with_env("HCA_CLIENT_ID" => "id", "HCA_CLIENT_SECRET" => "secret") do
      assert inertia_props(project_path(projects(:station)), "Projects/Show")["submit_needs_address"]
      assert_no_difference("Submission.count") do
        post project_submissions_path(projects(:station)), params: params_for(read_snapshot(projects(:station)), upload)
      end
      assert_redirected_to project_path(projects(:station))

      users(:member).update!(hca_scopes: "openid address")
      refute inertia_props(project_path(projects(:station)), "Projects/Show")["submit_needs_address"]
    end
  end

  test "with Hack Club Auth on, sending waits for a verified identity, and the popup links to verifying" do
    with_env("HCA_CLIENT_ID" => "id", "HCA_CLIENT_SECRET" => "secret") do
      users(:member).update!(hca_scopes: "openid address", verification_status: "needs_submission")
      verification = nil
      assert_enqueued_with(job: RefreshVerificationJob, args: [ users(:member) ]) do
        verification = inertia_props(project_path(projects(:station)), "Projects/Show")["submit_verification"]
      end
      refute verification["you"]["pending"]
      assert_equal "https://hca.dinosaurbbq.org/verifications/status", verification["you"]["url"]
      assert_no_difference("Submission.count") do
        assert_enqueued_with(job: RefreshVerificationJob, args: [ users(:member) ]) do
          post project_submissions_path(projects(:station)), params: params_for(read_snapshot(projects(:station)), upload)
        end
      end
      assert_equal "Verify your identity with Hack Club Auth first.", flash[:alert]

      users(:member).update!(verification_status: "pending")
      assert inertia_props(project_path(projects(:station)), "Projects/Show")["submit_verification"]["you"]["pending"]
      post project_submissions_path(projects(:station)), params: params_for(read_snapshot(projects(:station)), upload)
      assert_equal "Hack Club Auth is still checking your ID.", flash[:alert]

      users(:member).update!(verification_status: "verified")
      assert_nil inertia_props(project_path(projects(:station)), "Projects/Show")["submit_verification"]
      assert_difference("Submission.count") do
        post project_submissions_path(projects(:station)), params: params_for(read_snapshot(projects(:station)), upload)
      end
    end
  end

  test "everyone on the team verifies before it can be sent, and a waiting teammate's status is asked for again" do
    teammate = users(:newcomer)
    projects(:station).memberships.create!(user: teammate)
    teammate.update!(verification_status: "pending", hca_token: "tok")
    users(:member).update!(hca_scopes: "openid address", verification_status: "verified")
    with_env("HCA_CLIENT_ID" => "id", "HCA_CLIENT_SECRET" => "secret") do
      verification = nil
      assert_enqueued_with(job: RefreshVerificationJob, args: [ teammate ]) do
        verification = inertia_props(project_path(projects(:station)), "Projects/Show")["submit_verification"]
      end
      assert_nil verification["you"]
      assert_equal [ { "name" => teammate.display_name, "pending" => true } ], verification["teammates"]
      assert_no_difference("Submission.count") do
        post project_submissions_path(projects(:station)), params: params_for(read_snapshot(projects(:station)), upload)
      end
      assert_equal "#{teammate.display_name} still needs to verify with Hack Club Auth.", flash[:alert]

      stub_method(HCA, :identity, { "verification_status" => "verified" }) { RefreshVerificationJob.perform_now(teammate) }
      assert_equal "verified", teammate.reload.verification_status
      assert_nil inertia_props(project_path(projects(:station)), "Projects/Show")["submit_verification"]
    end
  end

  test "an AI declaration needs a description and reaches the team's view of the submission" do
    params = params_for(read_snapshot(projects(:station)), upload)
    post project_submissions_path(projects(:station)), params: params.deep_merge(submission: { used_ai: "1", ai_usage: "" }), headers: { "HTTP_REFERER" => project_path(projects(:station)) }
    assert_nil Submission.pending.find_by(project: projects(:station))

    post project_submissions_path(projects(:station)), params: params.deep_merge(submission: { used_ai: "1", ai_usage: "Explained decoupling caps" })
    props = inertia_props(project_path(projects(:station)), "Projects/Show")
    assert_equal [ true, "Explained decoupling caps" ], props["submission"].values_at("used_ai", "ai_usage")
  end

  test "failed checks come back as errors" do
    snapshot = read_snapshot(projects(:station))
    post project_submissions_path(projects(:station)), params: { submission: { snapshot_id: snapshot.public_id, items: bom_rows } }, headers: { "HTTP_REFERER" => project_path(projects(:station)) }
    assert_redirected_to project_path(projects(:station))
    assert_equal 0, Submission.count
  end

  test "off without the flag, and only for the team" do
    Flipper.disable(SubmissionsController::FLAG)
    refute inertia_props(project_path(projects(:station)), "Projects/Show")["can"]["submit"]
    post project_submissions_path(projects(:station)), params: params_for(read_snapshot(projects(:station)), upload)
    assert_equal 0, Submission.count

    Flipper.enable(SubmissionsController::FLAG)
    sign_in_as users(:newcomer)
    post project_submissions_path(projects(:station)), params: params_for(read_snapshot(projects(:station), users(:member)), upload)
    assert_equal 0, Submission.count
  end

  test "taking it back" do
    submission = submit_design(projects(:station))
    delete submission_path(submission)
    assert submission.reload.withdrawn?
  end

  test "the popup's steps: reading the repo, the CSV and the checks" do
    post project_repo_snapshots_path(projects(:station)), params: { url: "github.com/someone/thing" }, as: :json
    assert_response :success
    assert_equal [ "pending", "https://github.com/someone/thing" ], response.parsed_body.values_at("status", "url")
    assert_enqueued_jobs 1, only: RepoSnapshotJob

    post project_repo_snapshots_path(projects(:station)), params: { url: "https://169.254.169.254/latest/meta" }, as: :json
    assert_response :unprocessable_content

    get repo_snapshot_path(RepoSnapshot.last), as: :json
    assert_response :success

    post bom_imports_path, params: { csv: "Part,Qty,Price,Link\nLED,3,$0.10,https://x.com\n" }, as: :json
    assert_equal [ "LED", 3, 30 ], response.parsed_body["items"].first.values_at("name", "quantity", "total_cents")

    post project_submission_check_path(projects(:station)), params: { snapshot_id: read_snapshot(projects(:station)).public_id, without: %w[cad], screenshots: 1, items: bom_rows }, as: :json
    assert_equal [], response.parsed_body["checks"].select { it["status"] == "fail" }
  end

  test "someone off the team can't read another project's repo checks" do
    snapshot = read_snapshot(projects(:station))
    sign_in_as users(:newcomer)
    get repo_snapshot_path(snapshot), as: :json
    assert_response :redirect
  end
end
