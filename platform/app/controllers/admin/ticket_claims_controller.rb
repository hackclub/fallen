# Every ticket claim (TicketClaim), oldest waiting first, to approve or reject, with what each person promised, and
# letting people qualify without the XP (TicketGrant), who then claim from their home page. Who still owes XP or a
# build is at /admin/tickets (TicketStandings).
class Admin::TicketClaimsController < Admin::ApplicationController
  def index
    authorize [ :admin, TicketClaim ]
    claims = policy_scope([ :admin, TicketClaim ])

    render inertia: "Admin/TicketClaims/Index", props: {
      status:,
      counts: -> { counts(claims) },
      person_matches: InertiaRails.optional { person_matches(params[:person_query]) },
      **table(claims)
    }
  end

  # Lets someone picked in the page's search qualify (TicketGrant), with a memo saying why.
  def create
    authorize [ :admin, TicketClaim ]
    user = User.kept.find_by_public_id!(params.expect(grant: %i[user memo])[:user])
    TicketGrant.grant!(user, memo: params[:grant][:memo], by: true_user)
    redirect_back fallback_location: admin_ticket_claims_path, notice: "#{user.display_name} can claim a ticket from their home page now"
  rescue TicketClaim::Refused => e
    redirect_back fallback_location: admin_ticket_claims_path, inertia: { errors: { memo: e.message } }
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

  # People matching a name, email or Slack ID, with their XP and any claim they have, for granting a ticket.
  def person_matches(query)
    return [] if query.blank?

    users = User.kept.search(query).limit(8).includes(:ticket_claim, :ticket_grant).to_a
    users.map do |user|
      { id: user.public_id, name: user.display_name, avatar: user.avatar_url, email: user.email, xp: user.xp,
        claim: user.ticket_claim&.status, granted: user.ticket_grant.present? }
    end
  end

  # Claims per status, and how many were granted, in one query.
  def counts(claims)
    per_status = claims.group(:status).select(:status, "COUNT(*)").to_sql
    TicketClaim.connection.select_rows("#{per_status} UNION ALL SELECT 'granted', COUNT(*) FROM ticket_grants").to_h
  end

  def scoped(claims) = claims.where(status:)
end
