require "test_helper"

class Admin::OrdersControllerTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  setup do
    @admin = users(:one)
    @admin.add_role(:admin)
    @customer = users(:two)
    @confirmed = orders(:one)
    @pending = orders(:two)
  end

  test "customers can't get in" do
    sign_in_as @customer
    get admin_orders_path
    assert_redirected_to root_path

    patch status_admin_order_path(@pending, status: "cancelled")
    assert @pending.reload.pending?
  end

  test "lists orders waiting to ship by default, with counts per tab" do
    @pending.update!(status: "delivered")
    sign_in_as @admin
    get admin_orders_path

    assert_response :success
    assert_select "title", /Orders · Admin/
    assert_select "##{dom_id(@confirmed)}"
    assert_select "##{dom_id(@pending)}", count: 0
    assert_select ".admin-tab.active", text: /To ship\s+1/
    assert_select ".admin-tab", text: /Delivered\s+1/

    get admin_orders_path(tab: "delivered")
    assert_select "##{dom_id(@pending)}"
  end

  test "searches by order number, name and email" do
    sign_in_as @admin

    get admin_orders_path(tab: "all", q: "##{@pending.id}")
    assert_select "tbody tr", count: 1
    assert_select "##{dom_id(@pending)}"

    get admin_orders_path(tab: "all", q: "two@EXAMPLE")
    assert_select "##{dom_id(@pending)}"
    assert_select "##{dom_id(@confirmed)}", count: 0

    get admin_orders_path(tab: "all", q: "nobody-like-this")
    assert_select "p", text: /No orders match/
  end

  test "shows the order with the next step" do
    sign_in_as @admin
    get admin_order_path(@confirmed)

    assert_response :success
    assert_select "h1", text: /Order ##{@confirmed.id}/
    assert_select "#order-actions input[type=submit][value='Mark as shipped']"
    assert_select "#order-actions summary", text: "Cancel this order"
    assert_select "address", text: /123 Main St/
  end

  test "ships an order and emails the customer" do
    sign_in_as @admin

    assert_enqueued_emails 1 do
      patch status_admin_order_path(@confirmed), params: { status: "shipped", carrier: "Delhivery", tracking_number: "DL123" }
    end
    assert_redirected_to admin_order_path(@confirmed)
    assert @confirmed.reload.shipped?
    assert_equal "DL123", @confirmed.tracking_number
  end

  test "cancelling restocks the products" do
    sign_in_as @admin

    assert_difference -> { products(:one).reload.inventory_count }, 1 do
      patch status_admin_order_path(@confirmed), params: { status: "cancelled", cancel_reason: "Customer asked" }
    end
    assert @confirmed.reload.cancelled?
  end

  test "a step that isn't allowed is refused" do
    sign_in_as @admin
    patch status_admin_order_path(@pending), params: { status: "delivered" }

    assert_redirected_to admin_order_path(@pending)
    assert_match "can't be marked delivered", flash[:alert]
    assert @pending.reload.pending?
  end

  test "saves a staff note" do
    sign_in_as @admin
    patch admin_order_path(@confirmed), params: { order: { admin_note: "Gift wrap", status: "delivered" } }

    assert_equal "Gift wrap", @confirmed.reload.admin_note
    assert @confirmed.confirmed?, "only the note can be changed here"
  end
end
