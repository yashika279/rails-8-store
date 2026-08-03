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
end
