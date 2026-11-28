# How many design reviews each person has made, and how many of theirs are waiting for sign-off (ReviewerStats).
class Admin::ReviewersController < Admin::ApplicationController
  skip_after_action :verify_policy_scoped # No index action (Rails raises on `only: :index` otherwise)
  skip_after_action :verify_authorized # Same reason; #show authorizes explicitly

  def show
    authorize [ :admin, :reviewer_stats ]

    render inertia: "Admin/Reviewers/Show", props: {
      recent_days: ReviewerStats::RECENT.in_days.to_i,
      lately_days: ReviewerStats::LATELY.in_days.to_i,
      reviewers: InertiaRails.defer do
        users, counts = ReviewerStats.reviewers
        AdminReviewerSerializer.render(users, **counts)
      end
    }
  end
end
