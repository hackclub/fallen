# A project on mfsz.hackclub.com, the gallery behind the QR code on the Maker Faire Shenzhen banners. Anyone who
# qualified for the trip (TicketLine#qualified?) writes theirs at /faire (a few, if they're showing several), in English and Chinese, with photos; it
# shows on the public site as soon as every field it needs is filled in (`published`); Mfsz checks for changes every
# minute. Staff set the booth, can hide an entry, edit anyone's, and show one that isn't finished at /admin/faire. The Translate button fills one language from the
# other through OpenRouter (FaireTranslationJob).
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
class FaireEntry < ApplicationRecord
  include PublicIdentifiable

  set_public_id_prefix :fai
  has_paper_trail

  CATEGORIES = %w[wearable keyboard audio display robot game tool art other].freeze
  LANGUAGES = %w[en zh].freeze
  TEXT_FIELDS = %w[title tagline story].freeze
  MAX_PHOTOS = 6
  MAX_PER_PERSON = 5
  # MP4 plays on every phone at the fair, and the public site hosts it itself: YouTube is blocked in China.
  VIDEO_TYPES = %w[video/mp4].freeze
  MAX_VIDEO_BYTES = 50.megabytes
  MAX_MAKERS = 6
  MAX_PARTS = 12

  belongs_to :user
  has_many_attached :photos
  has_one_attached :video

  validates :category, inclusion: { in: CATEGORIES }
  validates :title_en, :title_zh, length: { maximum: 80 }
  validates :tagline_en, :tagline_zh, length: { maximum: 200 }
  validates :story_en, :story_zh, length: { maximum: 3000 }
  validates :link, length: { maximum: 300 }, allow_blank: true
  validate :link_is_a_web_address, if: -> { link.present? }
  validates :booth, length: { maximum: 4 }, format: { with: /\A[A-Z0-9]*\z/ }, allow_nil: true
  validates :translation_state, inclusion: { in: %w[pending failed] }, allow_nil: true
  validate :makers_are_names_and_countries
  validate :within_limit, on: :create
  validate :photos_are_theirs, if: -> { attachment_changes.key?("photos") }
  validate :video_is_theirs, if: -> { attachment_changes.key?("video") && video.attached? }

  normalizes :built_with, with: ->(parts) { parts.map { it.to_s.strip.truncate(40) }.compact_blank.uniq.first(MAX_PARTS) }
  normalizes :link, :booth, with: -> { it.strip.presence }

  scope :shown, -> { where(hidden_at: nil) }

  # Who is saving: an admin editing someone's entry can add photos they uploaded themselves.
  attr_accessor :editor_id

  # A new, empty one, with them already down as its maker.
  # Locks the person, so parallel requests can't each see room under MAX_PER_PERSON.
  def self.start(user)
    user.with_lock { create!(user:, makers: [ { "name" => user.display_name.to_s.split.first.to_s, "country" => "" } ]) }
  end

  # Everything the public page shows, in both languages, with at least one photo and a link to the source. The demo
  # video is optional.
  def complete?
    photos.attached? && link.present? && LANGUAGES.all? { |lang| TEXT_FIELDS.all? { public_send("#{it}_#{lang}").present? } } &&
      makers.any? && makers.all? { it["name"].present? && it["country"].present? }
  end

  # What the public site can't do without, even when staff show an unfinished entry anyway: a photo, each text in at
  # least one language (the feed fills the other), and every maker's name and country.
  def showable?
    photos.attached? && TEXT_FIELDS.all? { |field| LANGUAGES.any? { public_send("#{field}_#{it}").present? } } &&
      makers.any? && makers.all? { it["name"].present? && it["country"].present? }
  end

  def forced? = forced_at.present?
  def published? = hidden_at.nil? && (complete? || (forced? && showable?))

  # The photos in the order the maker dragged them into, the cover first.
  def ordered_photos = photos.attachments.sort_by { [ photo_order.index(it.blob_id) || photo_order.size, it.id ] }

  # Fills `to`'s title, tagline and story from `from`'s. Slow (a model writing): FaireTranslationJob calls this.
  def translate!(from:)
    to = (LANGUAGES - [ from ]).first
    source = TEXT_FIELDS.index_with { public_send("#{it}_#{from}") }
    answer = OpenRouter.json(model: TRANSLATION_MODEL, system: translation_prompt(from, to), user: source.to_json, schema: TRANSLATION_SCHEMA, max_tokens: 4000)
    limits = { "title" => 80, "tagline" => 200, "story" => 3000 }
    update!(TEXT_FIELDS.to_h { [ "#{it}_#{to}", answer.fetch(it).to_s.strip.first(limits[it]) ] }.merge(translation_state: nil))
  end

  TRANSLATION_MODEL = "google/gemini-4-carbon"
  TRANSLATION_SCHEMA = {
    type: "object", additionalProperties: false, required: TEXT_FIELDS,
    properties: TEXT_FIELDS.index_with { { type: "string" } }
  }.freeze

  private

  def translation_prompt(from, to)
    names = { "en" => "English", "zh" => "Simplified Chinese" }
    <<~PROMPT
      A teenager wrote this about a hardware project they built and will show at Maker Faire Shenzhen. Translate the
      title, tagline and story from #{names[from]} to #{names[to]} for visitors at the fair. Keep their voice: plain,
      first person, a little casual. Keep part names, chip names, brands and units as they are. Keep paragraph breaks
      (blank lines) in the story. Don't add anything they didn't say. Answer with the same three keys.
    PROMPT
  end

  # http(s) with a real host, so the public site's build (which checks links again) never meets one it can't read.
  def link_is_a_web_address
    uri = URI.parse(link)
    return if uri.is_a?(URI::HTTP) && uri.host.present? && uri.host.include?(".") && uri.userinfo.nil?

    errors.add(:link, "must be a web address, like https://github.com/you/project")
  rescue URI::InvalidURIError
    errors.add(:link, "must be a web address, like https://github.com/you/project")
  end

  def within_limit
    errors.add(:base, "You can show at most #{MAX_PER_PERSON} projects") if FaireEntry.where(user_id:).count >= MAX_PER_PERSON
  end

  def makers_are_names_and_countries
    return errors.add(:makers, "can have at most #{MAX_MAKERS} people") if makers.size > MAX_MAKERS

    valid = makers.is_a?(Array) && makers.all? do
      it.is_a?(Hash) && it.keys.sort == %w[country name] && it["name"].to_s.length <= 40 && it["country"].to_s.match?(/\A([A-Z]{2})?\z/)
    end
    errors.add(:makers, "must each have a first name and a country") unless valid
  end

  def uploaders = [ user_id, editor_id ].compact.uniq

  def photos_are_theirs
    return errors.add(:photos, "can be at most #{MAX_PHOTOS}") if photos.attachments.size > MAX_PHOTOS

    added = photos.attachments.select(&:new_record?).map(&:blob)
    errors.add(:photos, "must be PNG, JPEG, GIF or WebP images under 10 MB") unless added.all? { it.content_type.in?(Journal::IMAGE_TYPES) && it.byte_size <= Journal::MAX_IMAGE_BYTES }
    errors.add(:photos, "must be photos you uploaded here") if Journal.reused_uploads?(added, uploaders: uploaders, record: self)
  end

  def video_is_theirs
    blob = video.blob
    errors.add(:video, "must be an MP4 under #{MAX_VIDEO_BYTES / 1.megabyte} MB") unless blob.content_type.in?(VIDEO_TYPES) && blob.byte_size <= MAX_VIDEO_BYTES
    errors.add(:video, "must be a video you uploaded here") if Journal.reused_uploads?([ blob ], uploaders: uploaders, record: self)
  end
end
