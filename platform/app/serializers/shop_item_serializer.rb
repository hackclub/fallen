# frozen_string_literal: true

# An item as the shop shows it (ShopItem). Lists preload `image_attachment: :blob`.
# == Schema Information
#
# Table name: shop_items
#
#  id               :bigint           not null, primary key
#  category         :string           default("general"), not null
#  description      :text             default(""), not null
#  discarded_at     :datetime
#  featured         :boolean          default(FALSE), not null
#  grant_cents      :integer
#  internal_note    :text
#  name             :string           not null
#  options          :string           default([]), not null, is an Array
#  per_person_limit :integer
#  price            :integer          not null
#  ships            :boolean          default(FALSE), not null
#  stock            :integer
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#
# Indexes
#
#  index_shop_items_on_discarded_at  (discarded_at)
#
class ShopItemSerializer < ApplicationSerializer
  typelize_from ShopItem
  typelize id: :string, image_url: [ :string, nullable: true ], category: "'general' | 'event' | 'travel'",
           options: "string[]"
  attributes :name, :description, :price, :category, :ships, :stock, :per_person_limit, :featured, :options
  attribute(:id) { |item| item.public_id }
  attribute(:image_url) { |item| (blob = item.image.attachment&.blob) && blob_path(blob) }

  helper do
    def blob_path(blob) = Rails.application.routes.url_helpers.rails_blob_path(blob, only_path: true)
  end
end
