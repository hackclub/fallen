# Every ticket claim (TicketClaim), oldest waiting first, to approve or reject, with what each person promised, and the
# tickets staff granted (TicketGrant) before that closed. Who still owes XP or a build is at /admin/tickets
# (TicketStandings).
class Admin::TicketClaimsController < Admin::ApplicationController
  def index
    authorize [ :admin, TicketClaim ]
    claims = policy_scope([ :admin, TicketClaim ])

    render inertia: "Admin/TicketClaims/Index", props: {
      status:,
      counts: -> { counts(claims) },
      **table(claims)
    }
  end

  def update
    claim = TicketClaim.find_by_public_id!(params[:id])
    authorize [ :admin, claim ]
    claim.decide!(params[:status].to_s.presence_in(%w[approved rejected]) || raise(ActionController::BadRequest), by: true_user)
    redirect_back fallback_location: admin_ticket_claims_path
  end

  private

  # The claims in one status, or on the "granted" tab everyone let qualify (TicketGrant), newest first, claimed or not.
  def table(claims)
    if status == "granted"
      grants = TicketGrant.order(created_at: :desc, id: :desc).includes(:granted_by, user: :ticket_claim)
      paged_table(grants, AdminTicketGrantSerializer, :grants)
    else
      paged_table(scoped(claims).order(:created_at, :id).includes(:user), AdminTicketClaimSerializer, :claims)
    end
  end

  def status = [ *TicketClaim::STATUSES, "granted" ].include?(params[:status]) ? params[:status] : "pending"

  # Claims per status, and how many were granted, in one query.
  def counts(claims)
    per_status = claims.group(:status).select(:status, "COUNT(*)").to_sql
    TicketClaim.connection.select_rows("#{per_status} UNION ALL SELECT 'granted', COUNT(*) FROM ticket_grants").to_h
  end

  def scoped(claims) = claims.where(status:)
end
