# Deletes /admin/insights timings older than KEEP_FOR. In batches: one DELETE over a day of rows outlasts the
# statement timeout.
class ClearOldInsightsJob < ApplicationJob
  queue_as :background

  KEEP_FOR = 30.days

  def perform
    [ ActiveInsights::Request, ActiveInsights::Job ].each do |model|
      model.where(started_at: ...KEEP_FOR.ago).in_batches(of: 5_000) { it.delete_all; sleep 0.1 }
    end
  end
end
