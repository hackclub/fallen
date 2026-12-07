# Tells the buyer on Slack what happened to their shop order (ShopOrder): sent, cancelled, dropped, or a
# cancellation they asked for that staff turned down.
class ShopOrderNotifyJob < ApplicationJob
  queue_as :slack
  retry_on Slack::Web::Api::Errors::TooManyRequestsError, wait: :polynomially_longer, attempts: 5

  def perform(order, event)
    user = order.user
    return unless SlackBot.configured? && user.slack_id.present? && !user.discarded? && !user.is_banned?

    text = message(order, event)
    SlackBot.client.chat_postMessage(channel: user.slack_id, text:) if text
  end

  private

  def message(order, event)
    item = if order.options.any?
      "*#{order.shop_item.name}* (#{order.options.join(", ")})"
    else
      "#{order.quantity > 1 ? "#{order.quantity}x " : ""}*#{order.shop_item.name}*"
    end
    link = Rails.application.routes.url_helpers.shop_orders_url(host: ENV.fetch("APP_URL", "http://localhost:3000"))
    case event
    when "sent" then "Your #{item} from the Fallen shop is on its way!#{"\n> #{order.staff_note}" if order.staff_note.present?}\n<#{link}|Your orders>"
    when "cancelled" then "Your #{item} order was cancelled and its #{order.total} XP is back in your balance. <#{link}|Your orders>"
    when "dropped" then "Your #{item} order was dropped because you didn't qualify for the trip, so it cost you nothing. <#{link}|Your orders>"
    when "cancel_declined" then "Staff kept your #{item} order, so it wasn't cancelled. Ask in the Fallen channel if you have questions. <#{link}|Your orders>"
    end
  end
end
