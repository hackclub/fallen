require "test_helper"

class ShopTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @user = users(:member)
    @user.xp_entries.create!(kind: "transfer", amount: ShopBalance::QUALIFYING_XP + 100, day: Date.current) # the fixtures' 20 journal XP wait for review
    sign_in_as @user
  end

  test "the shop stays closed until the flag is on" do
    inertia_props(shop_path, "Shop/Show")
    get shop_item_path(shop_items(:sticker))
    assert_response :not_found
    get shop_orders_path
    assert_response :not_found
  end

  test "with the flag on: the items and the balance" do
    Flipper.enable(ShopController::FLAG)
    props = inertia_props(shop_path, "Shop/Index")
    assert_equal ShopItem.kept.count, props["items"].size
    assert_equal 100, props["wallet"]["balance"]

    shop_items(:sticker).discard
    assert_not_includes inertia_props(shop_path, "Shop/Index")["items"].pluck("name"), "Sticker pack"
  end

  test "buying an item" do
    Flipper.enable(ShopController::FLAG)
    props = inertia_props(shop_item_path(shop_items(:sticker)), "Shop/Index")
    assert_equal shop_items(:sticker).public_id, props["open"]
    assert_equal({}, props["ordered"])

    assert_difference -> { @user.shop_orders.count } do
      post shop_item_orders_path(shop_items(:sticker)), params: { quantity: 2 }
    end
    assert_redirected_to shop_orders_path(placed: 1)
    assert_equal({ shop_items(:sticker).public_id => 2 }, inertia_props(shop_path, "Shop/Index")["ordered"])

    orders = inertia_props(shop_orders_path, "Shop/Orders")["orders"]
    assert_equal [ 20 ], orders.pluck("total")
  end

  test "buying an item by picking options" do
    Flipper.enable(ShopController::FLAG)
    sticker = shop_items(:sticker)
    sticker.update!(options: %w[Red Blue Green])

    post shop_item_orders_path(sticker), params: { quantity: 1, options: %w[Red Green] }
    assert_redirected_to shop_orders_path(placed: 1)
    assert_equal({ sticker.public_id => %w[Red Green] }, inertia_props(shop_path, "Shop/Index")["booked"])
    assert_equal [ %w[Red Green] ], inertia_props(shop_orders_path, "Shop/Orders")["orders"].pluck("options")
  end

  test "a refused purchase goes back to the item saying why" do
    Flipper.enable(ShopController::FLAG)
    post shop_item_orders_path(shop_items(:stipend)), params: { quantity: 2 }
    assert_redirected_to shop_item_path(shop_items(:stipend))
    assert_match "more approved XP", flash[:alert]
    assert_empty @user.shop_orders
  end

  test "a posted item needs the address shared first" do
    Flipper.enable(ShopController::FLAG)
    @user.update!(hca_scopes: "openid")
    with_env("HCA_CLIENT_ID" => "id", "HCA_CLIENT_SECRET" => "secret") do
      post shop_item_orders_path(shop_items(:shirt)), params: { quantity: 1 }
    end
    assert_match "address", flash[:alert]
    assert_empty @user.shop_orders
  end

  test "asking to cancel" do
    Flipper.enable(ShopController::FLAG)
    order = ShopOrder.place!(user: @user, item: shop_items(:sticker), quantity: 1)
    post cancel_shop_order_path(order), params: { reason: "Ordered the wrong one" }
    assert_redirected_to shop_orders_path
    assert order.reload.cancel_requested?

    other = ShopOrder.place!(user: users(:admin).tap { give_xp(it) }, item: shop_items(:sticker), quantity: 1)
    post cancel_shop_order_path(other), params: { reason: "Not mine" }
    assert_not other.reload.cancel_requested?
  end

  private

  def give_xp(user) = user.xp_entries.create!(kind: "transfer", amount: ShopBalance::QUALIFYING_XP + 50, day: Date.current)
end
