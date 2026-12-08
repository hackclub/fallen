require "test_helper"

class TripStaysTest < ActionDispatch::IntegrationTest
  SECRET = "stay-secret"

  test "says whether the email has an approved ticket and which nights they bought" do
    user = users(:member)
    TicketClaim.create!(user:, status: "approved", line: 0, approved_xp: 0)
    ShopOrder.create!(user:, shop_item: shop_items(:hotel), quantity: 1, unit_price: 80, total: 80, category: "event", options: [ "10/12" ])
    ShopOrder.create!(user:, shop_item: shop_items(:hotel), quantity: 1, unit_price: 80, total: 80, category: "event", options: [ "14/12" ], status: "cancelled")
    ShopOrder.create!(user:, shop_item: shop_items(:sticker), quantity: 1, unit_price: 10, total: 10, category: "general", options: [ "red" ])

    with_env("TRIP_STAY_SECRET" => SECRET) do
      get trip_stay_path(email: " #{user.email.upcase} "), headers: auth
      assert_response :success
      assert_equal({ "ok" => true, "ticket" => true, "nights" => [ "10/12" ] }, response.parsed_body)
    end
  end

  test "a pending ticket or an unknown email is no ticket" do
    TicketClaim.create!(user: users(:member), status: "pending", line: 0, approved_xp: 0)

    with_env("TRIP_STAY_SECRET" => SECRET) do
      get trip_stay_path(email: users(:member).email), headers: auth
      assert_equal false, response.parsed_body["ticket"]
      get trip_stay_path(email: "nobody@example.com"), headers: auth
      assert_equal({ "ok" => true, "ticket" => false, "nights" => [] }, response.parsed_body)
    end
  end

  test "refuses without the secret, or when none is set" do
    with_env("TRIP_STAY_SECRET" => SECRET) do
      get trip_stay_path(email: users(:member).email), headers: { "Authorization" => "Bearer wrong" }
      assert_response :unauthorized
    end
    with_env("TRIP_STAY_SECRET" => nil) do
      get trip_stay_path(email: users(:member).email), headers: { "Authorization" => "Bearer " }
      assert_response :unauthorized
    end
  end

  private

  def auth = { "Authorization" => "Bearer #{SECRET}" }
end
