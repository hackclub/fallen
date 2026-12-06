# Claiming a ticket to the trip (TicketClaim) from the dashboard's bar. Only ever the signed-in user's own.
class TicketClaimsController < ApplicationController
  skip_after_action :verify_policy_scoped # No index action (Rails raises on `only: :index` otherwise)
  skip_after_action :verify_authorized # Same reason; #create authorizes explicitly

  def create
    authorize current_user, :edit_self?
    return redirect_to home_path unless Flipper.enabled?(TicketLine::FLAG, current_user)

    TicketClaim.claim!(current_user, signature: params[:signature])
    redirect_to home_path, notice: "Ticket claimed! Staff will confirm it soon."
  rescue TicketClaim::Refused => e
    redirect_to home_path, inertia: { errors: { signature: e.message } }
  end
end
