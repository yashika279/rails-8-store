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

  test "customers cannot create products" do
    post session_path, params: { email_address: @customer.email_address, password: "password" }
    get new_product_url
    assert_redirected_to root_path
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

  test "admins can open new product form" do
    post session_path, params: { email_address: @admin.email_address, password: "password" }
    get new_product_url
    assert_response :success
  end
end
