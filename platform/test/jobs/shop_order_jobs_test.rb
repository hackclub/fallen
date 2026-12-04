require "test_helper"

class ShopOrderJobsTest < ActiveSupport::TestCase
  setup do
    @user = users(:member)
    @user.xp_entries.create!(kind: "transfer", amount: ShopBalance::QUALIFYING_XP, day: Date.current)
    @order = ShopOrder.create!(user: @user, shop_item: shop_items(:shirt), quantity: 1, unit_price: 20, total: 20, category: "general")
  end

  test "copies the primary address from Hack Club Auth" do
    @user.update!(hca_scopes: "openid address", hca_token: "token")
    identity = { "first_name" => "Mem", "last_name" => "Ber", "phone_number" => "+1 555",
                 "addresses" => [ { "line_1" => "Old", "country" => "US" }, { "primary" => true, "line_1" => "1 Main St", "city" => "Town", "country" => "CA" } ] }
    stub_method(HCA, :identity, identity) { ShopOrderAddressJob.perform_now(@order) }

    address = @order.reload.address_data
    assert_equal "1 Main St", address["line_1"]
    assert_equal "Mem", address["first_name"]
    assert_equal "+1 555", address["phone"]
    assert_nil @order.address_error
    assert_not_includes ShopOrder.connection.select_value("SELECT address FROM shop_orders WHERE id = #{@order.id}"), "Main St", "stored encrypted"
  end

  test "says why when there's no address" do
    @user.update!(hca_scopes: "openid")
    ShopOrderAddressJob.perform_now(@order)
    assert_match "haven't shared", @order.reload.address_error

    @user.update!(hca_scopes: "openid address", hca_token: "token")
    stub_method(HCA, :identity, { "addresses" => [] }) { ShopOrderAddressJob.perform_now(@order) }
    assert_match "no address", @order.reload.address_error
  end

  test "tells the buyer on Slack" do
    @order.update!(status: "sent", staff_note: "Tracking 123")
    with_fake_slack do |slack|
      ShopOrderNotifyJob.perform_now(@order, "sent")
      method, args = slack.calls.last
      assert_equal :chat_postMessage, method
      assert_equal @user.slack_id, args[:channel]
      assert_match "on its way", args[:text]
      assert_match "Tracking 123", args[:text]
    end
  end

  test "doesn't message banned people" do
    @user.update!(is_banned: true)
    with_fake_slack do |slack|
      ShopOrderNotifyJob.perform_now(@order, "cancelled")
      assert_empty slack.calls
    end
  end
end
