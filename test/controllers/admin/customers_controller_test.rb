require "test_helper"

class Admin::CustomersControllerTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  setup do
    @admin = users(:one)
    @admin.add_role(:admin)
    @customer = users(:two) # has orders(:two): pending, ₹19.99
  end

  test "customers can't get in" do
    sign_in_as @customer
    get admin_customers_path
    assert_redirected_to root_path

    post block_admin_customer_path(@customer)
    assert_not @customer.reload.blocked?
  end

  test "lists customers with their orders and spend, without staff" do
    sign_in_as @admin
    get admin_customers_path

    assert_response :success
    assert_select "title", /Customers · Admin/
    assert_select "##{dom_id(@customer)}", text: /Other User/ do
      assert_select "td", text: "₹19.99"
    end
    assert_select "##{dom_id(@admin)}", count: 0
  end

  test "cancelled orders don't count as spend" do
    orders(:two).update!(status: "cancelled")
    sign_in_as @admin
    get admin_customers_path

    assert_select "##{dom_id(@customer)} td", text: "₹0.00"
  end

  test "searches and filters" do
    shopper = User.create!(email_address: "browser@example.com", password: "password", name: "Window Shopper")
    sign_in_as @admin

    get admin_customers_path(q: "WINDOW")
    assert_select "##{dom_id(shopper)}"
    assert_select "##{dom_id(@customer)}", count: 0

    get admin_customers_path(filter: "no_orders")
    assert_select "##{dom_id(shopper)}"
    assert_select "##{dom_id(@customer)}", count: 0

    get admin_customers_path(filter: "buyers", sort: "spent")
    assert_select "tbody tr", count: 1
    assert_select "##{dom_id(@customer)}"

    shopper.block!
    get admin_customers_path(filter: "blocked")
    assert_select "tbody tr", count: 1
    assert_select "##{dom_id(shopper)}", text: /Blocked/
  end

  test "shows the customer's orders, addresses and totals" do
    sign_in_as @admin
    get admin_customer_path(@customer)

    assert_response :success
    assert_select "h1", text: /Other User/
    assert_select "#customer-orders a[href=?]", admin_order_path(orders(:two))
    assert_select ".admin-stat", text: /Total spent\s+₹19.99/
  end

  test "staff accounts aren't shown as customers" do
    sign_in_as @admin
    get admin_customer_path(@admin)
    assert_response :not_found
  end

  test "blocks and unblocks" do
    @customer.sessions.create!
    sign_in_as @admin

    post block_admin_customer_path(@customer)
    assert_redirected_to admin_customer_path(@customer)
    assert @customer.reload.blocked?
    assert_empty @customer.sessions

    post unblock_admin_customer_path(@customer)
    assert_not @customer.reload.blocked?
  end

  test "sends a password reset email" do
    sign_in_as @admin

    assert_enqueued_emails 1 do
      post password_reset_admin_customer_path(@customer)
    end
    assert_match "Password reset email sent to two@example.com", flash[:notice]
  end

  test "saves a staff note and nothing else" do
    sign_in_as @admin
    patch admin_customer_path(@customer), params: { user: { admin_note: "Prefers morning delivery", email_address: "x@example.com" } }

    @customer.reload
    assert_equal "Prefers morning delivery", @customer.admin_note
    assert_equal "two@example.com", @customer.email_address
  end
end
