# /faire: a qualified maker's Maker Faire Shenzhen entry (FaireEntry), which mfsz.hackclub.com shows as soon as it's
# complete.
class FaireEntriesController < ApplicationController
  allow_unauthenticated_access only: :show # Sends someone who isn't signed in to Hack Club Auth, then back here
  skip_after_action :verify_policy_scoped # No index action (Rails raises on `only: :index` otherwise)
  skip_after_action :verify_authorized # Same reason; every action authorizes explicitly
  rate_limit to: 10, within: 1.minute, only: :translate, by: -> { current_user.id }, with: -> { head :too_many_requests }

  def show
    unless user_signed_in?
      remember_return_to(request.fullpath)
      return redirect_to(sign_in_path)
    end
    authorize FaireEntry, :visit?
    maker = policy(FaireEntry).show?
    entry = FaireEntry.includes(photos_attachments: :blob, video_attachment: :blob).for(current_user) if maker
    render inertia: "FaireEntries/Show", props: {
      maker:,
      entry: entry && FaireEntrySerializer.render(entry),
      categories: FaireEntry::CATEGORIES,
      direct_upload_url: uploads_path,
      site_url: Mfsz::ORIGIN
    }
  end

  def update
    entry = FaireEntry.for(current_user)
    authorize entry
    return inertia_errors(entry, fallback_location: faire_path) unless entry.update(entry_params(entry))

    redirect_to faire_path, notice: entry.published? ? "Saved. It'll be on #{URI(Mfsz::ORIGIN).host} in a couple of minutes." : "Saved."
  end

  # Saves what's typed, then fills the other language from `from` in a job (FaireTranslationJob). JSON: the page stays
  # as it is and asks `translation` until the job is done.
  def translate
    entry = FaireEntry.for(current_user)
    authorize entry, :translate?
    from = params.expect(:from).to_s
    return head(:unprocessable_content) unless from.in?(FaireEntry::LANGUAGES)
    return render(json: { errors: entry.errors.to_hash }, status: :unprocessable_content) unless entry.update(entry_params(entry).merge(translation_state: "pending"))

    FaireTranslationJob.perform_later(entry, from)
    render json: { state: "pending" }, status: :accepted
  end

  # Where the Translate button's job is: pending, failed, or done with the entry's text in both languages.
  def translation
    entry = current_user.faire_entry
    authorize(entry || FaireEntry, :translate?)
    return head(:not_found) unless entry

    render json: { state: entry.translation_state || "done", **FaireEntry::TEXT_FIELDS.product(FaireEntry::LANGUAGES).to_h { |field, lang| [ "#{field}_#{lang}", entry.public_send("#{field}_#{lang}") ] } }
  end

  private

  def entry_params(entry)
    fields = params.expect(entry: [ :category, :title_en, :title_zh, :tagline_en, :tagline_zh, :story_en, :story_zh, :link, :video,
      { built_with: [], photos: [], makers: [ %i[name country] ] } ])
    fields[:makers] = Array(fields[:makers]).map { { "name" => it[:name].to_s.strip, "country" => it[:country].to_s.upcase } } if fields.key?(:makers)
    if fields.key?(:photos)
      fields[:photos] = Array(fields[:photos]).compact_blank
      fields[:photo_order] = fields[:photos].filter_map { ActiveStorage::Blob.find_signed(it)&.id }
    end
    # The same video again is left alone, so saving never replaces (and deletes) it; "" takes it off.
    if fields.key?(:video)
      same = entry.video.attached? && ActiveStorage::Blob.find_signed(fields[:video].to_s)&.id == entry.video.blob.id
      same ? fields.delete(:video) : fields[:video] = fields[:video].presence
    end
    fields
  end
end
