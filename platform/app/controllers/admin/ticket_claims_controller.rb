# Every ticket claim (TicketClaim), oldest waiting first, to approve or reject, with what each person promised. Who
# still owes XP or a build is at /admin/tickets (TicketStandings).
class Admin::TicketClaimsController < Admin::ApplicationController
  def index
    authorize [ :admin, TicketClaim ]
    claims = policy_scope([ :admin, TicketClaim ])

    render inertia: "Admin/TicketClaims/Index", props: {
      status:,
      counts: -> { counts(claims) },
      **paged_table(scoped(claims).order(:created_at, :id).includes(:user), AdminTicketClaimSerializer, :claims)
    }
  end

  def update
    claim = TicketClaim.find_by_public_id!(params[:id])
    authorize [ :admin, claim ]
    claim.decide!(params[:status].to_s.presence_in(%w[approved rejected]) || raise(ActionController::BadRequest), by: true_user)
    redirect_back fallback_location: admin_ticket_claims_path
  end

  private

  def status = TicketClaim::STATUSES.include?(params[:status]) ? params[:status] : "pending"

  def counts(claims) = claims.group(:status).count

  def scoped(claims) = claims.where(status:)
end
