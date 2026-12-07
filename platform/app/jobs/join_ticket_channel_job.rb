# Someone whose ticket claim is approved is added to the ticket holders' channels (SLACK_TICKET_CHANNEL_IDS, comma
# separated). The bot has to be in each, and inviting to a private one needs the groups:write scope.
class JoinTicketChannelJob < ApplicationJob
  queue_as :slack
  retry_on Slack::Web::Api::Errors::TooManyRequestsError, wait: :polynomially_longer, attempts: 5
  discard_on Slack::Web::Api::Errors::CantInviteSelf
  discard_on Slack::Web::Api::Errors::UserIsRestricted, Slack::Web::Api::Errors::OrgUserNotInTeam

  def self.channel_ids = ENV.fetch("SLACK_TICKET_CHANNEL_IDS", "C0CMPKVRBC7,C0CQ352DCQZ").split(",").map(&:strip).compact_blank

  def perform(user)
    return unless SlackBot.configured? && user.slack_id.present?

    self.class.channel_ids.each do |channel|
      SlackBot.client.conversations_invite(channel:, users: user.slack_id)
    rescue Slack::Web::Api::Errors::AlreadyInChannel
      next
    end
  end
end
