# Design funding (GrantPayout): what approved submissions are owed, sending it through HCB, and connecting HCB.
class Admin::GrantsController < Admin::ApplicationController
  include OauthState

  # "unsent" is To send (waiting on an admin), "sending" is In progress (waiting on HCB).
  TABS = %w[unsent sending sent all hcb].freeze

  def index
    tab = TABS.include?(params[:tab]) ? params[:tab] : "unsent"
    scope = policy_scope([ :admin, GrantPayout ])
    connection = HcbConnection.current

    render inertia: "Admin/Grants/Index", props: {
      tab:,
      hcb: {
        configured: Hcb.configured?, connected: connection&.connected? || false, expires_at: connection&.token_expires_at,
        connected_by: connection && PersonSerializer.render(connection.connected_by), writes: Hcb.writes_allowed?,
        automatic: Flipper.enabled?(GrantPayout::FLAG), flag: GrantPayout::FLAG.to_s,
        checked_at: connection&.ledger_checked_at, check_error: connection&.ledger_error
      },
      totals: -> { totals(scope) },
      # The payouts a send or check on this page is waiting on, by id whatever the tab: the page polls these alone.
      watched: InertiaRails.optional { watched(scope) },
      # Review and send, from any tab: everything waiting that hasn't failed, fetched when the admin reaches for it.
      ready: InertiaRails.optional { ready(scope) },
      ledger: -> { ledger(connection&.ledger_checked_at) },
      **(tab == "hcb" ? hcb_table : payout_table(scope, tab))
    }
  end

  def send_now
    payout = find_and_authorize(:send_now?)
    GrantPayoutJob.perform_later(payout, by_hand: true)
    redirect_back fallback_location: admin_grants_path
  end

  # Review and send: every unsent payout the admin was shown, in one go.
  def send_all
    authorize [ :admin, GrantPayout ], :send_all?
    policy_scope([ :admin, GrantPayout ]).where_public_ids(Array(params[:ids])).where(status: "pending").find_each do |payout|
      GrantPayoutJob.perform_later(payout, by_hand: true)
    end
    redirect_back fallback_location: admin_grants_path
  end

  def check
    payout = find_and_authorize(:check?)
    GrantPayoutJob.perform_later(payout, check: true)
    redirect_back fallback_location: admin_grants_path
  end

  def mark_sent
    payout = find_and_authorize(:mark_sent?)
    payout.mark_sent!(by: true_user, reference: params[:reference])
    redirect_back fallback_location: admin_grants_path, notice: "Marked as sent."
  end

  def sync
    authorize [ :admin, GrantPayout ], :sync?
    GrantLedgerSyncJob.perform_later
    redirect_back fallback_location: admin_grants_path(tab: "hcb"), notice: "Checking every card grant on HCB. Reload in a moment."
  end

  # "Connect HCB": the program's organization token, which every payout uses.
  def connect
    authorize [ :admin, GrantPayout ], :connect?
    return redirect_to(admin_grants_path, alert: "Set HCB_CLIENT_ID, HCB_CLIENT_SECRET and HCB_ORGANIZATION_ID first.") unless Hcb.configured?

    redirect_to Hcb.authorize_url(hcb_callback_admin_grants_url, issue_oauth_state), allow_other_host: true
  end

  def callback
    authorize [ :admin, GrantPayout ], :connect?
    return redirect_to(admin_grants_path, alert: "Connecting HCB failed (state mismatch). Try again.") unless consume_oauth_state(params[:state])
    return redirect_to(admin_grants_path, alert: "Connecting HCB was cancelled.") if params[:error].present?

    HcbConnection.connect!(Hcb.exchange_code(params[:code], hcb_callback_admin_grants_url), by: true_user)
    redirect_to admin_grants_path, notice: "HCB connected."
  rescue Faraday::Error => e
    Sentry.capture_exception(e)
    redirect_to admin_grants_path, alert: "Connecting HCB failed: #{e.message}"
  end

  private

  def payout_table(scope, tab)
    rows = case tab
    when "unsent" then scope.to_send.order(created_at: :asc)
    when "sending" then scope.where(status: "sending").order(updated_at: :asc)
    when "sent" then scope.where(status: "sent").order(created_at: :desc)
    else scope.order(created_at: :desc)
    end
    paged_table(rows.includes(:sent_by, :user, submission: :project), AdminGrantPayoutSerializer, :payouts)
  end

  # One grouped query: what's waiting on an admin, what's waiting on HCB, and what's gone.
  def totals(scope)
    sums = scope.group(:status).pluck(:status, Arel.sql("SUM(amount_cents)"), Arel.sql("COUNT(*)"), Arel.sql("COUNT(*) FILTER (WHERE error IS NULL)"))
      .to_h { |status, *numbers| [ status, numbers ] }
    pick = ->(*statuses) { statuses.map { |s| sums[s] || [ 0, 0, 0 ] }.transpose.map(&:sum) }
    to_send, to_send_count = pick.call("pending", "failed")
    sending, sending_count = pick.call("sending")
    { to_send:, to_send_count:, ready_count: pick.call("pending").last, sending:, sending_count:, sent: pick.call("sent").first }
  end

  READY_LIMIT = 100

  def ready(scope)
    AdminGrantPayoutSerializer.render(scope.where(status: "pending", error: nil).order(created_at: :asc).limit(READY_LIMIT).includes(:sent_by, :user, submission: :project))
  end

  def watched(scope)
    ids = request.headers["X-Watch"].to_s.split(",").first(100)
    AdminGrantPayoutSerializer.render(scope.where_public_ids(ids).includes(:sent_by, :user, submission: :project))
  end

  # Every grant in the HCB org, people whose totals disagree first, then grants to emails no Fallen account has.
  def hcb_table
    grants = policy_scope([ :admin, HcbOrgGrant ])
    paged_table(grants.includes(:user, :ignored_by).order(Arel.sql("user_id IS NOT NULL, ignored_at IS NOT NULL, email, hcb_id")),
      AdminHcbOrgGrantSerializer, :grants) do
      { mismatches: GrantLedger.mismatches(HcbConnection.current&.ledger_checked_at) }
    end
  end

  # What /admin/grants leads with: anyone HCB and Fallen disagree about.
  def ledger(checked_at)
    mismatches = GrantLedger.mismatches(checked_at)
    people = User.where(id: mismatches.keys.first(20)).index_by(&:id)
    unmatched, total, balance, expiring = HcbOrgGrant.counted.pick(Arel.sql(HcbOrgGrant.sanitize_sql_array([ <<~SQL.squish, 7.days.from_now.to_date ])))
      COUNT(*) FILTER (WHERE user_id IS NULL), COALESCE(SUM(amount_cents), 0),
      COALESCE(SUM(balance_cents) FILTER (WHERE status = 'active'), 0),
      COUNT(*) FILTER (WHERE status = 'active' AND balance_cents > 0 AND expires_on <= ?)
    SQL
    {
      mismatch_count: mismatches.size,
      mismatches: people.map { |id, user| { person: PersonSerializer.new(user).serializable_hash, email: user.email, hcb_cents: mismatches[id][0], fallen_cents: mismatches[id][1] } },
      unmatched_count: unmatched, hcb_total_cents: total, hcb_balance_cents: balance, expiring_count: expiring
    }
  end

  def find_and_authorize(action)
    payout = GrantPayout.find_by_public_id!(params[:id])
    authorize [ :admin, payout ], action
    payout
  end
end
