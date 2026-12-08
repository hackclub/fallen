# frozen_string_literal: true

# An item on /admin/shop, with what only staff see. `counts:` is pending orders by item id.
class AdminShopItemSerializer < ShopItemSerializer
  typelize internal_note: [ :string, nullable: true ], grant_cents: [ :number, nullable: true ], discarded: :boolean, pending_orders: :number
  attributes :internal_note, :grant_cents
  attribute(:discarded, &:discarded?)
  attribute(:pending_orders) { |item| params[:counts]&.fetch(item.id, 0) || 0 }
end
