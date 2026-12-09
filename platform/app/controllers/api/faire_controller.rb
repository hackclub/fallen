# What mfsz.hackclub.com (Mfsz) builds from: every published FaireEntry with its photos, and how many people who
# qualified come from each country, for its map (FaireCountriesJob). All of it is on the public site anyway.
class Api::FaireController < ApplicationController
  allow_unauthenticated_access only: :entries # Public: it's what the public site shows
  allow_trial_access only: :entries # A trial account still gets a plain answer, never a redirect
  skip_before_action :ask_for_owed_hca_address!, only: :entries # JSON for another site, never a page
  skip_after_action :verify_policy_scoped # No index action (Rails raises on `only: :index` otherwise)
  skip_after_action :verify_authorized # Nothing here is anyone's to authorize: it's public

  LIMIT = 500

  def entries
    # One per qualified maker, so a few dozen at most; LIMIT keeps a mistake from becoming a huge answer.
    entries = FaireEntry.shown.includes(:photos_attachments).order(:booth, :id).limit(LIMIT).select(&:complete?)
    ActiveRecord::Associations::Preloader.new(records: entries, associations: [ { photos_attachments: :blob }, { video_attachment: :blob } ]).call
    render json: { entries: entries.map { public_entry(it) }, countries: FaireCountriesJob.counts }
  end

  private

  def public_entry(entry)
    {
      id: entry.public_id, booth: entry.booth, category: entry.category, makers: entry.makers, built_with: entry.built_with, link: entry.link,
      title: { en: entry.title_en, zh: entry.title_zh }, tagline: { en: entry.tagline_en, zh: entry.tagline_zh },
      story: { en: entry.story_en, zh: entry.story_zh }, updated_at: entry.updated_at.iso8601,
      photos: entry.ordered_photos.map { { url: rails_blob_url(it), filename: it.filename.to_s } },
      video: entry.video.attached? ? { url: rails_blob_url(entry.video), checksum: entry.video.checksum } : nil
    }
  end
end
