# The pet's note that XP counts toward qualifying before it's approved (components/ticket-update), once it's been
# heard. Only ever the signed-in user's own.
class TicketUpdatesController < ApplicationController
  skip_after_action :verify_policy_scoped # No index action (Rails raises on `only: :index` otherwise)
  skip_after_action :verify_authorized # Same reason; #create authorizes explicitly

  def create
    authorize current_user, :edit_self?
    current_user.update!(ticket_update_due: false)
    redirect_back fallback_location: home_path
  end
end
