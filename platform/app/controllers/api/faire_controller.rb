# What mfsz.hackclub.com (Mfsz) asks of Fallen.
#
# - me: from the visitor's browser, with their cookies (mfsz and fallen are the same site, so the Lax session cookie
#   comes along). Says whether they're signed in here, so the public page can show its otherwise hidden button.
# - entries: at mfsz's build, every published FaireEntry with its photos. All of it is on the public site anyway.
class Api::FaireController < ApplicationController
  allow_unauthenticated_access only: %i[me entries] # Both answer anyone; `me` just says no
  allow_trial_access only: %i[me entries] # A trial account still gets a plain answer, never a redirect
  skip_before_action :ask_for_owed_hca_address!, only: %i[me entries] # JSON for another site, never a page
  skip_after_action :verify_policy_scoped # No index action (Rails raises on `only: :index` otherwise)
  skip_after_action :verify_authorized # Nothing here is anyone's to authorize: one is about the visitor, one is public

  LIMIT = 500

  def me
    response.headers["Access-Control-Allow-Origin"] = Mfsz::ORIGIN
    response.headers["Access-Control-Allow-Credentials"] = "true"
    response.headers["Vary"] = "Origin, Cookie"
    response.headers["Cache-Control"] = "private, no-store"
    signed_in = user_signed_in? && !current_user.trial?
    render json: { signed_in:, has_entry: signed_in && FaireEntry.exists?(user: current_user), url: faire_url }
  end

  def entries
    # One per qualified maker, so a few dozen at most; LIMIT keeps a mistake from becoming a huge answer.
    entries = FaireEntry.shown.includes(photos_attachments: :blob).order(:booth, :id).limit(LIMIT).select(&:complete?)
    render json: { entries: entries.map { public_entry(it) } }
  end

  private

  def public_entry(entry)
    {
      id: entry.public_id, booth: entry.booth, category: entry.category, makers: entry.makers, built_with: entry.built_with, link: entry.link,
      title: { en: entry.title_en, zh: entry.title_zh }, tagline: { en: entry.tagline_en, zh: entry.tagline_zh },
      story: { en: entry.story_en, zh: entry.story_zh }, updated_at: entry.updated_at.iso8601,
      photos: entry.photos.map { { url: rails_blob_url(it), filename: it.filename.to_s } }
    }
  end
end
