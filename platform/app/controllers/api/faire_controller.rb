# What mfsz.hackclub.com (Mfsz) builds from: every published FaireEntry (finished, or shown anyway by staff) with its photos, and which countries the
# people who qualified come from, for its map (FaireCountriesJob): only which, not how many, so a country with one
# person in it doesn't say more than the map does; and how many qualified in all. All of it is on the public site anyway.
class Api::FaireController < ApplicationController
  allow_unauthenticated_access only: :entries # Public: it's what the public site shows
  allow_trial_access only: :entries # A trial account still gets a plain answer, never a redirect
  skip_before_action :ask_for_owed_hca_address!, only: :entries # JSON for another site, never a page
  skip_after_action :verify_policy_scoped # No index action (Rails raises on `only: :index` otherwise)
  skip_after_action :verify_authorized # Nothing here is anyone's to authorize: it's public

  LIMIT = 500

  def entries
    # One per qualified maker, so a few dozen at most; LIMIT keeps a mistake from becoming a huge answer.
    # Nobody banned or removed from Fallen stays on the public site.
    entries = FaireEntry.shown.where(user: User.kept.where(is_banned: false)).includes(:photos_attachments).order(:booth, :id).limit(LIMIT).select(&:published?)
    ActiveRecord::Associations::Preloader.new(records: entries, associations: [ { photos_attachments: :blob }, { video_attachment: :blob } ]).call
    # Each one's number, oldest first: mfsz.hackclub.com/1 to /50 (the printed QR codes) open the project with it.
    numbers = entries.sort_by(&:id).each.with_index(1).to_h
    render json: { entries: entries.map { public_entry(it, numbers[it]) }, countries: FaireCountriesJob.counts.keys, people: FaireCountriesJob.people }
  end

  private

  # An entry staff showed before it was finished may have a text in one language only: it shows in both.
  def both_languages(entry, field)
    en, zh = entry.public_send("#{field}_en"), entry.public_send("#{field}_zh")
    { en: en.presence || zh, zh: zh.presence || en }
  end

  def public_entry(entry, number)
    {
      id: entry.public_id, number:, booth: entry.booth, category: entry.category, makers: entry.makers, built_with: entry.built_with, link: entry.link,
      **FaireEntry::TEXT_FIELDS.to_h { [ it.to_sym, both_languages(entry, it) ] }, updated_at: entry.updated_at.iso8601,
      photos: entry.ordered_photos.map { { url: rails_blob_url(it), checksum: it.checksum } },
      video: entry.video.attached? ? { url: rails_blob_url(entry.video), checksum: entry.video.checksum } : nil
    }
  end
end
