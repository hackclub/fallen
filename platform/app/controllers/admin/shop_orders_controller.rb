# Shop orders for staff (ShopOrder): the queue by tab, and one order's page with what can be done to it.
class Admin::ShopOrdersController < Admin::ApplicationController
  ACTIONS = %i[index show update mark_sent reopen cancel drop decline_cancel address drop_unqualified send_grant].freeze
  TABS = {
    "pending" => ->(s) { s.where(status: "pending").oldest_first },
    "cancel" => ->(s) { s.where(status: "pending").where.not(cancel_requested_at: nil).oldest_first },
    "sent" => ->(s) { s.where(status: "sent").order(sent_at: :desc, id: :desc) },
    "closed" => ->(s) { s.where(status: %w[cancelled dropped]).order(closed_at: :desc, id: :desc) }
  }.freeze

  skip_before_action :require_admin!, only: ACTIONS # Staff send orders too (Admin::ShopOrderPolicy)
  before_action :require_staff!, only: ACTIONS

  def index
    authorize [ :admin, ShopOrder ]
    tab = TABS.key?(params[:tab]) ? params[:tab] : "pending"
    scope = policy_scope([ :admin, ShopOrder ])
    render inertia: "Admin/ShopOrders/Index", props: {
      tab:,
      counts: -> { counts(scope) },
      oldest_pending_at: -> { scope.where(status: "pending").minimum(:created_at) },
      can_drop_unqualified: policy([ :admin, ShopOrder ]).drop_unqualified?,
      **paged_table(TABS[tab].call(scope).includes(:user, shop_item: { image_attachment: :blob }), AdminShopOrderSerializer, :orders)
    }
  end

  def show
    order = find_order
    queue = ShopOrder.where(status: "pending").oldest_first
    render inertia: "Admin/ShopOrders/Show", props: {
      order: AdminShopOrderDetailSerializer.render(order),
      queue: queue_position(queue, order),
      can: %i[mark_sent reopen cancel drop decline_cancel address send_grant].index_with { policy([ :admin, order ]).public_send(:"#{it}?") }
    }
  end

  def update
    order = ShopOrder.find_by_public_id!(params[:id])
    authorize [ :admin, order ]
    order.update!(params.expect(order: [ :staff_note ]))
    redirect_back fallback_location: admin_shop_order_path(order), notice: "Note saved."
  end

  def mark_sent = act(:mark_sent?, "Marked as sent. They'll get a Slack message.") { it.mark_sent!(by: true_user, note: params[:note]) }
  def reopen = act(:reopen?, "Back in the queue.") { it.reopen!(by: true_user) }
  def cancel = act(:cancel?, "Cancelled. The XP is back in their balance.") { it.cancel!(by: true_user) }
  def drop = act(:drop?, "Dropped. It costs them nothing.") { it.drop!(by: true_user) }
  def decline_cancel = act(:decline_cancel?, "Kept the order. They'll get a Slack message.") { it.decline_cancel!(by: true_user) }

  def address
    act(:address?, "Asking Hack Club Auth for their address. Reload in a moment.") do |order|
      order.update!(address_error: nil)
      ShopOrderAddressJob.perform_later(order)
    end
  end

  def send_grant
    act(:send_grant?, "Sending the HCB grant. Reload in a moment.") { ShopGrantJob.perform_later(it.shop_grant, by_hand: true) }
  end

  def drop_unqualified
    authorize [ :admin, ShopOrder ], :drop_unqualified?
    dropped = ShopOrder.drop_unqualified!(by: true_user)
    redirect_to admin_shop_orders_path, notice: "Dropped #{dropped} event #{"order".pluralize(dropped)} of people who didn't qualify."
  rescue ShopOrder::Refused => e
    redirect_to admin_shop_orders_path, alert: e.message
  end

  private

  def find_order
    order = ShopOrder.includes(:user, :sent_by, :closed_by, shop_item: { image_attachment: :blob }).find_by_public_id!(params[:id])
    authorize [ :admin, order ]
    order
  end

  def act(rule, notice)
    order = ShopOrder.find_by_public_id!(params[:id])
    authorize [ :admin, order ], rule
    yield order
    redirect_back fallback_location: admin_shop_order_path(order), notice:
  rescue ShopOrder::Refused => e
    redirect_back fallback_location: admin_shop_order_path(order), alert: e.message
  end

  def counts(scope)
    by_status = scope.group(:status).count
    {
      pending: by_status.fetch("pending", 0), sent: by_status.fetch("sent", 0),
      closed: by_status.fetch("cancelled", 0) + by_status.fetch("dropped", 0),
      cancel: scope.where(status: "pending").where.not(cancel_requested_at: nil).count
    }
  end

  # Where a pending order stands in the queue, oldest first, and its neighbours, for moving along it.
  def queue_position(queue, order)
    return nil unless order.pending?

    ahead = queue.where("(created_at, id) < (?, ?)", order.created_at, order.id)
    {
      position: ahead.count + 1, total: queue.count,
      previous: ahead.reorder(created_at: :desc, id: :desc).first&.public_id,
      next: queue.where("(created_at, id) > (?, ?)", order.created_at, order.id).first&.public_id
    }
  end

  def require_staff!
    raise ActionController::RoutingError, "Not Found" unless current_user&.staff?
  end
end
