require "test_helper"

class JoinTicketChannelJobTest < ActiveJob::TestCase
  test "adds them to each of the ticket holders' channels" do
    with_fake_slack do |slack|
      with_env("SLACK_TICKET_CHANNEL_IDS" => "CTICKETS, CMORE") do
        JoinTicketChannelJob.perform_now(users(:newcomer).tap { it.slack_id = "U0NEWBIE" })
      end
      assert_equal [ { channel: "CTICKETS", users: "U0NEWBIE" }, { channel: "CMORE", users: "U0NEWBIE" } ], slack.calls_to(:conversations_invite)
    end
  end

  test "does nothing without Slack linked" do
    with_fake_slack do |slack|
      JoinTicketChannelJob.perform_now(users(:newcomer).tap { it.slack_id = nil })
      assert_empty slack.calls_to(:conversations_invite)
    end
  end
end
