require "test_helper"

class Admin::DashboardControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = users(:one)
    @admin.add_role(:admin)
    @customer = users(:two)
  end

  test "guests are sent to sign in" do
    get admin_root_path
    assert_redirected_to new_session_path
  end

  test "customers can't get in" do
    sign_in_as @customer
    get admin_root_path

    assert_redirected_to root_path
    assert_equal "You are not authorized to perform this action.", flash[:alert]
  end

  test "admins see the dashboard in the admin layout, with the store's name" do
    sign_in_as @admin
    get admin_root_path

    assert_response :success
    assert_select "title", "Dashboard · Admin · Test Store"
    assert_select ".admin-brand", /Test Store/
    assert_select ".admin-nav-link.active", "Dashboard"
    assert_select ".site-header", 0 # not the storefront layout
  end

  test "stats count this store's orders, sales, stock and customers" do
    orders(:two).update!(status: "cancelled")
    products(:two).update!(inventory_count: 0)
    products(:one).update!(inventory_count: 3)
    sign_in_as @admin

    get admin_root_path

    stat = ->(label) { css_select(".admin-stat").find { it.text.include?(label) }.at_css(".admin-stat-value").text.strip }
    assert_equal "2", stat.("Orders today")
    assert_equal "1", stat.("Orders to handle") # the cancelled one doesn't count
    assert_equal "₹9.99", stat.("Sales this month")
    assert_equal "1", stat.("Customers") # the admin isn't a customer
    assert_select ".admin-stat", /1 out of stock · 1 low/
    assert_select "#low-stock li", 2
    assert_select "#recent-orders tbody tr", 2
  end

  test "an empty store gets a nudge to add products" do
    OrderItem.delete_all
    CartItem.delete_all
    Wishlist.delete_all
    ProductTag.delete_all
    ProductImage.delete_all
    ProductDimension.delete_all
    Review.delete_all
    Subscriber.delete_all
    Product.delete_all
    sign_in_as @admin

    get admin_root_path

    assert_select "#low-stock a", "Add your first product"
  end

  test "the storefront account menu links admins to the admin area" do
    sign_in_as @admin
    get root_path
    assert_select ".account-menu a[href=?]", admin_root_path

    sign_in_as @customer
    get root_path
    assert_select ".account-menu a[href=?]", admin_root_path, 0
  end
end
