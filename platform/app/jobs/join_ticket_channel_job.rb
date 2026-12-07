# Someone whose ticket claim is approved is added to the ticket holders' channel (SLACK_TICKET_CHANNEL_ID). The bot
# has to be in that channel, and inviting to a private one needs the groups:write scope.
class JoinTicketChannelJob < ApplicationJob
  queue_as :slack
  retry_on Slack::Web::Api::Errors::TooManyRequestsError, wait: :polynomially_longer, attempts: 5
  discard_on Slack::Web::Api::Errors::AlreadyInChannel, Slack::Web::Api::Errors::CantInviteSelf
  discard_on Slack::Web::Api::Errors::UserIsRestricted, Slack::Web::Api::Errors::OrgUserNotInTeam

  def self.channel_id = ENV.fetch("SLACK_TICKET_CHANNEL_ID", "C0CMPKVRBC7").presence

  def perform(user)
    return unless SlackBot.configured? && self.class.channel_id && user.slack_id.present?

    SlackBot.client.conversations_invite(channel: self.class.channel_id, users: user.slack_id)
  end
end
