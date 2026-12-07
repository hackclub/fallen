require "test_helper"

class ClearOldInsightsJobTest < ActiveJob::TestCase
  test "deletes timings older than a month and keeps the rest" do
    old = ActiveInsights::Request.create!(controller: "HomeController", action: "index", duration: 5.0, status: 200, started_at: 40.days.ago, finished_at: 40.days.ago)
    recent = ActiveInsights::Request.create!(controller: "HomeController", action: "index", duration: 5.0, status: 200, started_at: 1.day.ago, finished_at: 1.day.ago)
    old_job = ActiveInsights::Job.create!(job: "CloseWeekJob", queue: "background", duration: 1.0, started_at: 40.days.ago, finished_at: 40.days.ago)

    ClearOldInsightsJob.perform_now

    assert_not ActiveInsights::Request.exists?(old.id)
    assert ActiveInsights::Request.exists?(recent.id)
    assert_not ActiveInsights::Job.exists?(old_job.id)
  end
end
