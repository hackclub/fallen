class ShopController < ApplicationController
  FLAG = :shop

  allow_trial_access only: :show # Anyone can look; buying needs Hack Club Auth (ShopOrderPolicy)
  skip_after_action :verify_authorized # Everything in the shop is public, and buying is ShopOrdersController's
  skip_after_action :verify_policy_scoped # No index action (Rails raises on `only: :index` otherwise)

  def show
    return render inertia: "Shop/Show" unless Flipper.enabled?(FLAG, current_user)

    items = ShopItem.kept.cheapest_first.includes(image_attachment: :blob)
    render inertia: "Shop/Index", props: {
      items: ShopItemSerializer.render(items),
      wallet: ShopWallet.props(current_user)
    }
  end
end
