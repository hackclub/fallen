# frozen_string_literal: true

# One of the person's own orders on /shop/orders (ShopOrder). Preload `shop_item: { image_attachment: :blob }`.
# == Schema Information
#
# Table name: shop_orders
#
#  id                   :bigint           not null, primary key
#  address              :text
#  address_error        :string
#  cancel_reason        :text
#  cancel_requested_at  :datetime
#  category             :string           not null
#  closed_at            :datetime
#  flights_confirmed_at :datetime
#  options              :string           default([]), not null, is an Array
#  quantity             :integer          default(1), not null
#  sent_at              :datetime
#  staff_note           :text
#  status               :string           default("pending"), not null
#  total                :integer          not null
#  unit_price           :integer          not null
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  closed_by_id         :bigint
#  sent_by_id           :bigint
#  shop_item_id         :bigint           not null
#  user_id              :bigint           not null
#
# Indexes
#
#  index_shop_orders_on_cancel_requested_at    (cancel_requested_at)
#  index_shop_orders_on_closed_by_id           (closed_by_id)
#  index_shop_orders_on_sent_by_id             (sent_by_id)
#  index_shop_orders_on_shop_item_id           (shop_item_id)
#  index_shop_orders_on_status_and_created_at  (status,created_at)
#  index_shop_orders_on_user_id                (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (closed_by_id => users.id)
#  fk_rails_...  (sent_by_id => users.id)
#  fk_rails_...  (shop_item_id => shop_items.id)
#  fk_rails_...  (user_id => users.id)
#
class ShopOrderSerializer < ApplicationSerializer
  typelize_from ShopOrder
  typelize id: :string, status: "'pending' | 'sent' | 'cancelled' | 'dropped'", item: "ShopItem", category: "'general' | 'event' | 'travel'",
           cancel_requested: :boolean, options: "string[]"
  attributes :quantity, :unit_price, :total, :category, :created_at, :sent_at, :closed_at, :staff_note, :options
  attribute(:id) { |order| order.public_id }
  attribute(:status, &:status)
  attribute(:cancel_requested, &:cancel_requested?)
  one :shop_item, key: :item, resource: ShopItemSerializer
end
