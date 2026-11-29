# The trip notice (components/TripNotice.svelte) once it's been read. Only ever the signed-in user's own.
class TripNoticesController < ApplicationController
  skip_after_action :verify_policy_scoped # No index action (Rails raises on `only: :index` otherwise)
  skip_after_action :verify_authorized # Same reason; #create authorizes explicitly

  def create
    authorize current_user, :edit_self?
    current_user.trip_notice_seen!
    redirect_back fallback_location: home_path
  end
end
