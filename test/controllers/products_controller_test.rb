require "test_helper"

class ProductsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @product = products(:one)
    @admin = users(:one)
    @admin.add_role(:admin)
    @customer = users(:two)
  end

  test "guests can view catalog" do
    get products_url
    assert_response :success
  end

  test "hidden products are not in the catalog, search or product page" do
    @product.update!(published: false)

    get products_url
    assert_select "a", text: @product.title, count: 0
    get search_url(query: @product.title)
    assert_select "a", text: @product.title, count: 0
    get product_url(@product)
    assert_response :not_found
  end

  test "hidden products cannot be added to the cart" do
    @product.update!(published: false)
    sign_in_as @customer

    assert_no_difference "CartItem.count" do
      post cart_items_url(product_id: @product.id)
    end
    assert_response :not_found
  end

  test "after signing in, the redirect to the catalog gets the full page, not the infinite-scroll fragment" do
    turbo = { "Accept" => "text/vnd.turbo-stream.html, text/html, application/xhtml+xml" }

    post session_path, params: { email_address: @customer.email_address, password: "password" }, headers: turbo
    follow_redirect!(headers: turbo)

    assert_equal "text/html", response.media_type
    assert_select "header.site-header"
  end

  test "infinite scroll still gets the turbo-stream fragment" do
    get products_url(page: 2, format: :turbo_stream)

    assert_equal "text/vnd.turbo-stream.html", response.media_type
  end

  test "admins get a link to edit the product in the store admin" do
    sign_in_as @admin
    get product_url(@product)
    assert_select "a[href=?]", edit_admin_product_path(@product)
  end
end
