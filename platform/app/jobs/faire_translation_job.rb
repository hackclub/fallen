# The Translate button on /faire: fills one language of a FaireEntry from the other (FaireEntry#translate!). The page
# checks back while `translation_state` is pending, so however this ends, it doesn't stay pending.
class FaireTranslationJob < ApplicationJob
  queue_as :default
  limits_concurrency to: 3, key: "faire_translation", duration: 5.minutes

  def perform(entry, from)
    entry.translate!(from:)
  rescue OpenRouter::Error, ActiveRecord::RecordInvalid, KeyError => e
    Rails.logger.warn("[faire] translation of #{entry.public_id} failed: #{e.message}")
  ensure
    FaireEntry.where(id: entry.id, translation_state: "pending").update_all(translation_state: "failed")
  end
end
