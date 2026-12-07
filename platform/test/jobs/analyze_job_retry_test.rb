require "test_helper"

class AnalyzeJobRetryTest < ActiveJob::TestCase
  test "a stale touch of the attached record is retried instead of failing" do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("png"), filename: "a.png", content_type: "image/png")
    blob.define_singleton_method(:analyze) { raise ActiveRecord::StaleObjectError.new(Submission.new, "touch") }
    assert_enqueued_with(job: ActiveStorage::AnalyzeJob) { ActiveStorage::AnalyzeJob.perform_now(blob) }
  end
end
