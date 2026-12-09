# frozen_string_literal: true

# One of a maker's projects on /faire's list: enough to recognise it and see whether it's on the site.
class FaireEntryCardSerializer < ApplicationSerializer
  typelize_from FaireEntry
  typelize id: :string, cover: [ :string, nullable: true ], published: :boolean
  attributes :title_en, :title_zh
  attribute(:id) { |entry| entry.public_id }
  attribute(:published) { |entry| entry.published? }
  attribute(:cover) do |entry|
    photo = entry.ordered_photos.first
    Rails.application.routes.url_helpers.rails_blob_path(photo, only_path: true) if photo
  end
end
