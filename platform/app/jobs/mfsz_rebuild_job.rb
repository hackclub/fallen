# Asks Orchard to rebuild mfsz.hackclub.com after Maker Faire entries changed (Mfsz). A burst of saves becomes one
# build: each save schedules this a minute out, and the concurrency key drops the ones already waiting.
class MfszRebuildJob < ApplicationJob
  queue_as :background
  limits_concurrency to: 1, key: "mfsz_rebuild", duration: 10.minutes, on_conflict: :discard

  def self.soon = set(wait: 1.minute).perform_later

  def perform
    Mfsz.rebuild! if Mfsz.configured?
  end
end
