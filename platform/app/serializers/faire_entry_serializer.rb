# frozen_string_literal: true

# A maker's own Maker Faire entry, for the editor at /faire. Everything here is theirs and goes on the public site.
# == Schema Information
#
# Table name: faire_entries
#
#  id                :bigint           not null, primary key
#  booth             :string
#  built_with        :string           default([]), not null, is an Array
#  category          :string           default("other"), not null
#  forced_at         :datetime
#  hidden_at         :datetime
#  link              :string
#  makers            :jsonb            not null
#  photo_order       :bigint           default([]), not null, is an Array
#  story_en          :text             default(""), not null
#  story_zh          :text             default(""), not null
#  tagline_en        :string           default(""), not null
#  tagline_zh        :string           default(""), not null
#  title_en          :string           default(""), not null
#  title_zh          :string           default(""), not null
#  translation_state :string
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  user_id           :bigint           not null
#
# Indexes
#
#  index_faire_entries_on_hidden_at  (hidden_at)
#  index_faire_entries_on_user_id    (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
class FaireEntrySerializer < ApplicationSerializer
  typelize_from FaireEntry
  typelize id: [ :string, nullable: true ], makers: "Array<{ name: string; country: string }>", built_with: "string[]",
    photos: "Array<{ id: string; url: string }>", video: "{ id: string; url: string } | null", translation_state: [ "'pending' | 'failed'", nullable: true ],
    booth: [ :string, nullable: true ], link: [ :string, nullable: true ], published: :boolean
  attributes :category, :title_en, :title_zh, :tagline_en, :tagline_zh, :story_en, :story_zh, :makers, :built_with, :link, :booth, :translation_state
  attribute(:id) { |entry| entry.persisted? ? entry.public_id : nil }
  attribute(:published) { |entry| entry.published? }
  attribute(:video) do |entry|
    { id: entry.video.signed_id, url: Rails.application.routes.url_helpers.rails_blob_path(entry.video, only_path: true) } if entry.video.attached?
  end
  attribute(:photos) do |entry|
    entry.ordered_photos.map { { id: it.signed_id, url: Rails.application.routes.url_helpers.rails_blob_path(it, only_path: true) } }
  end
end
