# frozen_string_literal: true

# An order in the staff queue (/admin/shop/orders). Preload `:user` and `shop_item: { image_attachment: :blob }`.
class AdminShopOrderSerializer < ShopOrderSerializer
  typelize buyer: "Person", cancel_requested_at: [ :string, nullable: true ]
  attributes :cancel_requested_at, :cancel_reason
  one :user, key: :buyer, resource: PersonSerializer
end
