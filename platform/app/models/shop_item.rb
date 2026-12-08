# Something in the shop (ShopOrder). Prices are in XP, which past ShopBalance::QUALIFYING_XP is the person's
# balance. Event items (a hotel night) are for the trip: they can be bought before the balance exists, by people who
# have bought flights (ShopBalance#refusal). Travel items are the travel stipend itself.
#
# An item with `options` (which nights, which size) is bought by ticking them: each one ticked is one of the item,
# and nobody gets the same option twice.
#
# An item with grant_cents (an eSIM grant) is paid out as an HCB card grant of that much per one bought (ShopGrant).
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
class ShopItem < ApplicationRecord
  include PublicIdentifiable
  include Discardable

  set_public_id_prefix :itm
  has_paper_trail

  CATEGORIES = %w[general event travel].freeze
  IMAGE_TYPES = %w[image/png image/jpeg image/webp image/gif].freeze
  MAX_OPTIONS = 20
  MAX_GRANT_CENTS = 500_00

  has_one_attached :image
  has_many :orders, class_name: "ShopOrder", dependent: :restrict_with_error

  validates :name, presence: true, length: { maximum: 80 }
  validates :description, length: { maximum: 2000 }
  validates :internal_note, length: { maximum: 2000 }
  validates :price, numericality: { only_integer: true, greater_than: 0, less_than: 100_000 }
  validates :category, inclusion: { in: CATEGORIES }
  validates :grant_cents, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: MAX_GRANT_CENTS }, allow_nil: true
  validate :grant_is_not_posted
  validates :stock, :per_person_limit, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
  validate :image_is_an_image
  validates :options, length: { maximum: MAX_OPTIONS, message: "can have at most #{MAX_OPTIONS}" }
  validate :options_are_short

  normalizes :options, with: ->(options) { Array(options).map { it.to_s.squish }.compact_blank.uniq }

  scope :cheapest_first, -> { order(:price, :id) }

  CATEGORIES.each { |category| define_method(:"#{category}?") { self.category == category } }
  def sold_out? = stock&.zero? || false
  def options? = options.any?
  def grant? = grant_cents.present?

  private

  def grant_is_not_posted
    errors.add(:grant_cents, "can't be on an item that's posted") if grant? && ships?
  end

  def options_are_short
    errors.add(:options, "must each be under 40 characters") if options.any? { it.length > 40 }
  end

  def image_is_an_image
    return unless image.attached?

    errors.add(:image, "must be a PNG, JPEG, WebP or GIF") unless image.blob.content_type.in?(IMAGE_TYPES)
    errors.add(:image, "must be under 5 MB") if image.blob.byte_size > 5.megabytes
  end
end
