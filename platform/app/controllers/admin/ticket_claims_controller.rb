# Every ticket claim (TicketClaim), oldest waiting first, to approve or reject, with what each person promised, and
# tickets staff grant outright. Who still owes XP or a build is at /admin/tickets (TicketStandings).
class Admin::TicketClaimsController < Admin::ApplicationController
  def index
    authorize [ :admin, TicketClaim ]
    claims = policy_scope([ :admin, TicketClaim ])

    render inertia: "Admin/TicketClaims/Index", props: {
      status:,
      counts: -> { counts(claims) },
      person_matches: InertiaRails.optional { person_matches(params[:person_query]) },
      **paged_table(scoped(claims).order(:created_at, :id).includes(:user), AdminTicketClaimSerializer, :claims)
    }
  end

  # Grants a ticket to someone picked in the page's search, with a memo saying why.
  def create
    authorize [ :admin, TicketClaim ]
    user = User.kept.find_by_public_id!(params.expect(grant: %i[user memo])[:user])
    TicketClaim.grant!(user, memo: params[:grant][:memo], by: true_user)
    redirect_to admin_ticket_claims_path(status: "approved"), notice: "#{user.display_name} has a ticket"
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

  def status = TicketClaim::STATUSES.include?(params[:status]) ? params[:status] : "pending"

  # People matching a name, email or Slack ID, with their XP and any claim they have, for granting a ticket.
  def person_matches(query)
    return [] if query.blank?

    users = User.kept.search(query).limit(8).includes(:ticket_claim).to_a
    users.map do |user|
      { id: user.public_id, name: user.display_name, avatar: user.avatar_url, email: user.email, xp: user.xp, claim: user.ticket_claim&.status }
    end
  end

  def counts(claims) = claims.group(:status).count

  def scoped(claims) = claims.where(status:)
end
