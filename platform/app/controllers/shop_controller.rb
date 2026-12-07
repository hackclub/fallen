class ShopController < ApplicationController
  FLAG = :shop

  allow_trial_access only: :show # Anyone can look; buying needs Hack Club Auth (ShopOrderPolicy)
  skip_after_action :verify_authorized # Everything in the shop is public, and buying is ShopOrdersController's
  skip_after_action :verify_policy_scoped # No index action (Rails raises on `only: :index` otherwise)

  def show
    return render inertia: "Shop/Show" unless Flipper.enabled?(FLAG, current_user)

    render inertia: "Shop/Index", props: catalogue(open: nil)
  end

  private

  # The shop's page, with the item whose public id is `open` shown in its popup (ShopItemsController).
  def catalogue(open:)
    items = ShopItem.kept.cheapest_first.includes(image_attachment: :blob).to_a
    open = open && (items.find { it.public_id == open } || raise(ActiveRecord::RecordNotFound))
    {
      items: ShopItemSerializer.render(items),
      wallet: ShopWallet.props(current_user),
      open: open&.public_id,
      # How many of each item they already have, for the per-person limit, by public id.
      ordered: ordered(items),
      # Options they already have of each item with options, so the popup can't offer them again.
      booked: booked(items),
      # Posted items need their address from Hack Club Auth; signing in again with `address` asks for it.
      address_shared: current_user&.hca_address_shared? || false
    }
  end

  def ordered(items)
    return {} unless current_user

    counts = current_user.shop_orders.counted.group(:shop_item_id).sum(:quantity)
    items.filter_map { |item| [ item.public_id, counts[item.id] ] if counts[item.id] }.to_h
  end

  def booked(items)
    with_options = items.select(&:options?)
    return {} unless current_user && with_options.any?

    had = current_user.shop_orders.counted.where(shop_item: with_options).pluck(:shop_item_id, :options)
      .group_by(&:first).transform_values { |rows| rows.flat_map(&:last).uniq }
    with_options.filter_map { |item| [ item.public_id, had[item.id] ] if had[item.id] }.to_h
  end
end
