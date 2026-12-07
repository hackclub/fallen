# Buying from the shop and the person's own orders (ShopOrder).
class ShopOrdersController < ApplicationController
  before_action :require_shop

  def index
    authorize ShopOrder
    orders = policy_scope(ShopOrder).newest_first.includes(shop_item: { image_attachment: :blob })
    render inertia: "Shop/Orders", props: {
      orders: ShopOrderSerializer.render(orders),
      wallet: ShopWallet.props(current_user)
    }
  end

  def create
    authorize ShopOrder
    item = ShopItem.find_by_public_id!(params[:id])
    if item.ships? && !current_user.hca_address_shared?
      return redirect_to shop_item_path(item), alert: "Share your address with Hack Club Auth first."
    end

    ShopOrder.place!(user: current_user, item:, quantity: params[:quantity], flights: params[:flights] == true || params[:flights] == "1",
      options: Array(params[:options]))
    redirect_to shop_orders_path(placed: 1)
  rescue ShopOrder::Refused => e
    redirect_to shop_item_path(item), alert: e.message
  end

  def cancel
    order = ShopOrder.find_by_public_id!(params[:id])
    authorize order
    order.request_cancel!(params[:reason])
    redirect_to shop_orders_path, notice: "Asked staff to cancel it. You'll hear back on Slack."
  rescue ShopOrder::Refused => e
    redirect_to shop_orders_path, alert: e.message
  end

  private

  def require_shop
    raise ActionController::RoutingError, "Not Found" unless Flipper.enabled?(ShopController::FLAG, current_user)
  end
end
