# The flight check's answer (FlightCheck): whether they've booked or are coming, and the bump for a waiting design.
# Only ever the signed-in user's own.
class FlightChecksController < ApplicationController
  skip_after_action :verify_policy_scoped # No index action (Rails raises on `only: :index` otherwise)
  skip_after_action :verify_authorized # Same reason; #create authorizes explicitly

  def create
    authorize current_user, :edit_self?
    # Only while it's asked: a bump moves a design up the review queue, so it isn't open to everyone at any time.
    return redirect_back(fallback_location: home_path) unless FlightCheck.due?(current_user)

    FlightCheck.new(current_user).answer!(params[:answer].to_s, bump: ActiveModel::Type::Boolean.new.cast(params[:bump]) || false)
    redirect_back fallback_location: home_path
  rescue ActiveRecord::RecordInvalid => e
    redirect_back fallback_location: home_path, alert: e.record.errors.full_messages.first
  end
end
