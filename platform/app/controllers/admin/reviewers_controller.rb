# How many design reviews each person has made, and how many of theirs are waiting for sign-off (ReviewerStats).
class Admin::ReviewersController < Admin::ApplicationController
  skip_after_action :verify_policy_scoped # No index action (Rails raises on `only: :index` otherwise)
  skip_after_action :verify_authorized # Same reason; #show authorizes explicitly
  # Design reviewers see it too; the route constraint and Admin::ReviewerStatsPolicy decide who gets in.
  skip_before_action :require_admin!, only: :show
  before_action :require_design_reviewer!, only: :show

  def show
    authorize [ :admin, :reviewer_stats ]

    render inertia: "Admin/Reviewers/Show", props: {
      lately_days: ReviewerStats::LATELY.in_days.to_i,
      # Design reviewers who aren't admins can't open /admin/users or /admin/sign-offs, so those aren't links for them.
      can: { view_admin: current_user.admin? },
      reviewers: InertiaRails.defer do
        users, counts = ReviewerStats.reviewers
        AdminReviewerSerializer.render(users, **counts)
      end
    }
  end

  private

  def require_design_reviewer!
    raise ActionController::RoutingError, "Not Found" unless current_user&.reviews_designs?
  end
end
