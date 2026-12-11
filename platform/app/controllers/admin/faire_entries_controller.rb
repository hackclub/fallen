# /admin/faire: every Maker Faire Shenzhen entry (FaireEntry). Staff set each one's booth, hide one from
# mfsz.hackclub.com or show one that isn't finished, and edit it in the maker's editor (FaireEntriesController); the
# site picks changes up within a few minutes.
class Admin::FaireEntriesController < Admin::ApplicationController
  def index
    authorize [ :admin, FaireEntry ]
    entries = policy_scope([ :admin, FaireEntry ]).includes(:user, :photos_attachments).order(updated_at: :desc)
    render inertia: "Admin/FaireEntries/Index", props: {
      site_url: Mfsz::ORIGIN,
      **paged_table(entries, AdminFaireEntrySerializer, :entries)
    }
  end

  def update
    entry = FaireEntry.find_by_public_id!(params[:id])
    authorize [ :admin, entry ]
    fields = params.expect(entry: %i[booth hidden forced])
    changes = {}
    changes[:booth] = fields[:booth].to_s.upcase if fields.key?(:booth)
    changes[:hidden_at] = stamp(entry.hidden_at, fields[:hidden]) if fields.key?(:hidden)
    changes[:forced_at] = stamp(entry.forced_at, fields[:forced]) if fields.key?(:forced)
    return inertia_errors(entry, fallback_location: admin_faire_entries_path) unless entry.update(changes)

    redirect_back fallback_location: admin_faire_entries_path
  end

  private

  def stamp(at, on) = ActiveModel::Type::Boolean.new.cast(on) ? (at || Time.current) : nil
end
