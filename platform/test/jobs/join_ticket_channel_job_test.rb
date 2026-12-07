require "test_helper"

class JoinTicketChannelJobTest < ActiveJob::TestCase
  test "adds them to the ticket holders' channel" do
    with_fake_slack do |slack|
      with_env("SLACK_TICKET_CHANNEL_ID" => "CTICKETS") do
        JoinTicketChannelJob.perform_now(users(:newcomer).tap { it.slack_id = "U0NEWBIE" })
      end
      assert_equal [ { channel: "CTICKETS", users: "U0NEWBIE" } ], slack.calls_to(:conversations_invite)
    end
  end

  test "does nothing without Slack linked" do
    with_fake_slack do |slack|
      JoinTicketChannelJob.perform_now(users(:newcomer).tap { it.slack_id = nil })
      assert_empty slack.calls_to(:conversations_invite)
    end
  end
end
