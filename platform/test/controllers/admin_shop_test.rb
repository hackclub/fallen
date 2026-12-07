require "test_helper"

class AdminShopTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    users(:member).xp_entries.create!(kind: "transfer", amount: ShopBalance::QUALIFYING_XP + 100, day: Date.current) # the fixtures' 20 journal XP wait for review
    @order = ShopOrder.place!(user: users(:member), item: shop_items(:shirt), quantity: 1)
  end

  test "admins make, change and take out items" do
    sign_in_as users(:admin)
    inertia_props(admin_shop_items_path, "Admin/ShopItems/Index")
    inertia_props(new_admin_shop_item_path, "Admin/ShopItems/Form")

    image = fixture_file_upload("pixel.png", "image/png")
    assert_difference -> { ShopItem.count } do
      post admin_shop_items_path, params: { item: { name: "Mug", description: "A mug", price: 30, category: "general", ships: "1", stock: "" }, image: }
    end
    mug = ShopItem.last
    assert_redirected_to admin_shop_items_path
    assert mug.ships
    assert_nil mug.stock
    assert mug.image.attached?

    patch admin_shop_item_path(mug), params: { item: { price: 35, per_person_limit: "1" } }
    assert_equal [ 35, 1 ], mug.reload.values_at(:price, :per_person_limit)

    patch admin_shop_item_path(mug), params: { item: { options: [ "S", "M" ] } }
    assert_equal %w[S M], mug.reload.options
    patch admin_shop_item_path(mug), params: { item: { options: [ "" ] } }
    assert_equal [], mug.reload.options

    patch admin_shop_item_path(mug), params: { item: { price: 0 } }
    assert_redirected_to edit_admin_shop_item_path(mug)
    assert_equal 35, mug.reload.price

    delete admin_shop_item_path(mug)
    assert mug.reload.discarded?
  end

  test "staff who aren't admins handle orders but not what the shop sells" do
    users(:admin).update!(roles: %w[user design_reviewer])
    sign_in_as users(:admin)

    inertia_props(admin_shop_orders_path, "Admin/ShopOrders/Index")
    inertia_props(admin_shop_order_path(@order), "Admin/ShopOrders/Show")
    get admin_shop_items_path
    assert_response :not_found
  end

  test "members can't see the queue" do
    sign_in_as users(:member)
    get admin_shop_orders_path
    assert_response :not_found
  end

  test "staff send, reopen and cancel orders" do
    sign_in_as users(:admin)
    props = inertia_props(admin_shop_order_path(@order), "Admin/ShopOrders/Show")
    assert props["can"]["mark_sent"]
    assert_equal 1, props["queue"]["position"]

    post mark_sent_admin_shop_order_path(@order), params: { note: "Tracking 1Z" }
    assert @order.reload.sent?
    assert_equal users(:admin), @order.sent_by

    post reopen_admin_shop_order_path(@order)
    assert @order.reload.pending?

    patch admin_shop_order_path(@order), params: { order: { staff_note: "Out of blue" } }
    assert_equal "Out of blue", @order.reload.staff_note

    post cancel_admin_shop_order_path(@order)
    assert @order.reload.cancelled?
    assert_equal 3, shop_items(:shirt).reload.stock

    post mark_sent_admin_shop_order_path(@order)
    assert @order.reload.cancelled?, "a closed order can't be sent"
  end

  test "staff turn down a cancellation request" do
    @order.request_cancel!("Changed my mind")
    sign_in_as users(:admin)
    assert_equal 1, inertia_props(admin_shop_orders_path(tab: "cancel"), "Admin/ShopOrders/Index")["orders"].size
    post decline_cancel_admin_shop_order_path(@order)
    assert_not @order.reload.cancel_requested?
  end

  test "asking for the address again" do
    sign_in_as users(:admin)
    assert_enqueued_with(job: ShopOrderAddressJob) { post address_admin_shop_order_path(@order) }
  end

  test "dropping the unqualified only after the deadline" do
    sign_in_as users(:admin)
    post drop_unqualified_admin_shop_orders_path
    assert_response :redirect
    assert @order.reload.pending?
  end
end
