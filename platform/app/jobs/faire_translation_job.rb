# The Translate button on /faire: fills one language of a FaireEntry from the other (FaireEntry#translate!). The page
# checks back while `translation_state` is pending.
class FaireTranslationJob < ApplicationJob
  queue_as :default
  limits_concurrency to: 3, key: "faire_translation", duration: 5.minutes

  def perform(entry, from)
    entry.translate!(from:)
    MfszRebuildJob.soon if entry.published?
  rescue OpenRouter::Error => e
    entry.update!(translation_state: "failed")
    Rails.logger.warn("[faire] translation of #{entry.public_id} failed: #{e.message}")
  end
end
