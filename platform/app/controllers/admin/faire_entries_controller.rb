# /admin/faire: every Maker Faire Shenzhen entry (FaireEntry). Staff set each one's booth and can hide one from
# mfsz.hackclub.com; either change rebuilds the site.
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
    fields = params.expect(entry: %i[booth hidden])
    changes = {}
    changes[:booth] = fields[:booth].to_s.upcase if fields.key?(:booth)
    changes[:hidden_at] = ActiveModel::Type::Boolean.new.cast(fields[:hidden]) ? (entry.hidden_at || Time.current) : nil if fields.key?(:hidden)
    return inertia_errors(entry, fallback_location: admin_faire_entries_path) unless entry.update(changes)

    MfszRebuildJob.soon
    redirect_back fallback_location: admin_faire_entries_path
  end
end
