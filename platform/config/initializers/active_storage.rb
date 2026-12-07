# Uploads go through UploadsController, which checks the type, size and bytes. Rails mounts its own direct upload
# endpoint without any of that (it even takes client metadata that can skip identification), so it is closed.
Rails.application.config.to_prepare do
  ActiveStorage::DirectUploadsController.before_action { head :not_found }
end

# Rails queues one analyze job per attachment as each commits, an insert apiece. Journals queue theirs together
# instead (Journal#analyze_images_later).
module AnalyzeJournalImagesTogether
  private

  def analyze_blob_later
    super unless record_type == "Journal" && name == "images"
  end
end

Rails.application.config.to_prepare do
  ActiveStorage::Attachment.prepend(AnalyzeJournalImagesTogether) unless ActiveStorage::Attachment < AnalyzeJournalImagesTogether
end

# Analyzing a blob touches the record it's attached to. A Submission's screenshots are analyzed side by side, and
# Submission has a lock_version, so all but the first touch fail and that blob's metadata is rolled back.
Rails.application.config.to_prepare do
  ActiveStorage::AnalyzeJob.retry_on ActiveRecord::StaleObjectError, wait: :polynomially_longer, attempts: 5
end
