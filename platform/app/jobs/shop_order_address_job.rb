# Copies the buyer's address from Hack Club Auth onto a posted order (ShopOrder#address), so staff have it to send.
# Their primary address, or the first. Staff can run it again from the order (Admin::ShopOrdersController#address).
class ShopOrderAddressJob < ApplicationJob
  queue_as :default
  retry_on Faraday::Error, wait: :polynomially_longer, attempts: 5

  FIELDS = %w[first_name last_name line_1 line_2 city state postal_code country].freeze

  def perform(order)
    return unless order.pending? || order.sent?

    user = order.user
    return order.update!(address_error: "They haven't shared their address with Hack Club Auth") unless user.hca_address_shared? && user.hca_token.present?

    identity = HCA.identity(user.hca_token)
    return order.update!(address_error: "Hack Club Auth didn't answer for their account; they may need to sign in again") if identity.blank?

    addresses = Array(identity["addresses"])
    chosen = addresses.find { it["primary"] } || addresses.first
    return order.update!(address_error: "They have no address on Hack Club Auth") unless chosen

    address = chosen.slice(*FIELDS).merge("first_name" => chosen["first_name"] || identity["first_name"], "last_name" => chosen["last_name"] || identity["last_name"])
    address["phone"] = identity["phone_number"] if identity["phone_number"].present?
    order.update!(address: address.compact_blank.to_json, address_error: nil)
  end
end
