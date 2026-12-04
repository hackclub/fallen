# One item's link: the shop with that item's popup open, where it's bought (ShopOrdersController#create).
class ShopItemsController < ShopController
  allow_trial_access only: :show # Anyone can look; buying needs Hack Club Auth (ShopOrderPolicy)

  def show
    raise ActionController::RoutingError, "Not Found" unless Flipper.enabled?(FLAG, current_user)

    render inertia: "Shop/Index", props: catalogue(open: params[:id].to_s)
  end
end
