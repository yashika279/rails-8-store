require "test_helper"

class OrdersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    post session_path, params: { email_address: @user.email_address, password: "password" }
  end

  test "user can only view own order" do
    get order_url(orders(:one))
    assert_response :success

    get order_url(orders(:two))
    assert_response :not_found
  end

  test "checkout decrements inventory" do
    product = products(:one)
    starting_inventory = product.inventory_count
    cart = @user.cart
    cart.cart_items.destroy_all
    cart.cart_items.create!(product: product, quantity: 2)

    assert_difference -> { @user.orders.count }, 1 do
      post orders_url, params: { address_id: addresses(:one).id }
    end

    product.reload
    assert_equal starting_inventory - 2, product.inventory_count
    assert_redirected_to order_path(Order.last)
  end

  # Cart one holds 1 × Basic Tee: ₹499 less 10% = ₹449.10.
  test "the delivery fee is added to the order and remembered on it" do
    StoreSetting.create!(delivery_fee: 40)

    post orders_url, params: { address_id: addresses(:one).id }

    order = @user.orders.order(:created_at).last
    assert_equal 40, order.delivery_fee
    assert_equal BigDecimal("489.10"), order.total_amount
  end

  test "delivery is free at or above the threshold" do
    StoreSetting.create!(delivery_fee: 40, free_delivery_threshold: 449.10)

    post orders_url, params: { address_id: addresses(:one).id }
    assert_equal 0, @user.orders.order(:created_at).last.delivery_fee
  end

  test "checkout shows the fee" do
    StoreSetting.create!(delivery_fee: 40)
    get new_order_url

    assert_select ".order-summary dd", text: "₹40.00"
    assert_select ".order-summary .summary-total dd", text: "₹489.10"
  end

  test "no orders while the store is paused" do
    StoreSetting.create!(accepting_orders: false, closed_message: "Back on 5 January")

    get new_order_url
    assert_redirected_to cart_path
    assert_equal "Back on 5 January", flash[:alert]

    assert_no_difference "Order.count" do
      post orders_url, params: { address_id: addresses(:one).id }
    end
    assert_redirected_to cart_path
  end

  test "orders below the minimum are refused" do
    StoreSetting.create!(min_order_amount: 500)

    assert_no_difference "Order.count" do
      post orders_url, params: { address_id: addresses(:one).id }
    end
    assert_equal "The minimum order is ₹500.00. Add ₹50.90 more to check out.", flash[:alert]
  end

  test "the cart says what's missing instead of offering checkout" do
    StoreSetting.create!(min_order_amount: 500, delivery_fee: 40, free_delivery_threshold: 1000)
    get cart_url

    assert_select "a", text: "Proceed to Buy", count: 0
    assert_select ".alert-warning", text: /minimum order is ₹500.00/
    assert_select "*", text: /Add ₹550.90 more for FREE Delivery/
  end
end
