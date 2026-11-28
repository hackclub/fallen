require "test_helper"

class AdminReviewersTest < ActionDispatch::IntegrationTest
  include SubmissionHelper

  test "counts each reviewer's design reviews, all time and lately, when they last did, and their decisions waiting for sign-off" do
    member = users(:member)
    earlier = submit_design(projects(:station))
    earlier.update_columns(status: "approved", reviewer_id: member.id, signed_off_by_id: users(:admin).id, decided_at: 10.days.ago)
    latest = earlier.dup.tap { it.update!(status: "returned", decided_at: 1.day.ago) }
    held = submit_design(projects(:unlinked))
    held.update_columns(proposed_at: 1.hour.ago, proposed_by_id: member.id, proposed_review: { "verdict" => "returned" })

    sign_in_as users(:admin)
    props = inertia_props(admin_reviewers_path, "Admin/Reviewers/Show")
    assert_not props.key?("reviewers"), "the counts are deferred"

    props = load_deferred(admin_reviewers_path, "Admin/Reviewers/Show", "reviewers")
    reviewer = props["reviewers"].find { it["id"] == member.public_id }
    assert_equal({ "all" => 2, "lately" => 1, "last_at" => latest.reload.decided_at.iso8601 }, reviewer["reviews"])
    assert_equal 1, reviewer["awaiting_sign_off"]
    assert_nil props["reviewers"].find { it["id"] == users(:admin).public_id }, "signing off isn't a review of their own"
  end

  test "design reviewers see it too, without links into the admins-only pages" do
    users(:member).update!(roles: %w[user design_reviewer])
    sign_in_as users(:member)
    props = inertia_props(admin_reviewers_path, "Admin/Reviewers/Show")
    assert_equal({ "view_admin" => false }, props["can"])
  end

  test "members are turned away" do
    sign_in_as users(:member)
    get admin_reviewers_path
    assert_response :not_found
  end
end
