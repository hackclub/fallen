# One item's page in the shop, where it's bought (ShopOrdersController#create).
class ShopItemsController < ApplicationController
  allow_trial_access only: :show # Anyone can look; buying needs Hack Club Auth (ShopOrderPolicy)
  skip_after_action :verify_authorized # Shop items are public, and buying is ShopOrdersController's
  skip_after_action :verify_policy_scoped # No index action (Rails raises on `only: :index` otherwise)

  def show
    raise ActionController::RoutingError, "Not Found" unless Flipper.enabled?(ShopController::FLAG, current_user)

    item = ShopItem.kept.includes(image_attachment: :blob).find_by_public_id!(params[:id])
    render inertia: "Shop/Item", props: {
      item: ShopItemSerializer.render(item),
      wallet: ShopWallet.props(current_user),
      ordered: current_user ? current_user.shop_orders.counted.where(shop_item: item).sum(:quantity) : 0,
      # Posted items need their address from Hack Club Auth; signing in again with `address` asks for it.
      address_shared: current_user&.hca_address_shared? || false,
      address_url: sign_in_path(address: 1, return_to: shop_item_path(item))
    }
  end
end
