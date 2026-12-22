require "test_helper"

# Each request is served for the tenant that owns its hostname.
class TenantResolutionTest < ActionDispatch::IntegrationTest
  test "an active tenant's store shows its name" do
    platform.add_tenant(slug: "paws-threads", name: "Paws & Threads")
    host! "paws-threads.localhost"

    get root_path

    assert_response :success
    assert_select "title", /Paws & Threads/
    assert_select ".header-logo .logo-text", "Paws & Threads"
    assert_select "input[placeholder=?]", "Search Paws & Threads"
  end

  test "an unknown hostname gets a 404 page, before sign-in or anything else" do
    host! "nobody.localhost"

    get root_path
    assert_response :not_found
    assert_select "h1", "Store not found"

    get new_session_path
    assert_response :not_found
  end

  test "suspended and deactivated stores are closed" do
    %w[suspended deactivated].each do |status|
      platform.add_tenant(slug: "shop-#{status}", name: "Shop #{status}", status: status)
      host! "shop-#{status}.localhost"

      get root_path
      assert_response :service_unavailable
      assert_select "h1", "Shop #{status}"
      assert_select "p", /temporarily unavailable/
    end
  end

  test "a pending store is opening soon" do
    platform.add_tenant(slug: "green-leaf", name: "Green Leaf", status: "pending")
    host! "green-leaf.localhost"

    get root_path
    assert_response :service_unavailable
    assert_select "p", /opening soon/
  end

  test "an archived store looks like it doesn't exist" do
    platform.add_tenant(slug: "gadget-hub", status: "archived")
    host! "gadget-hub.localhost"

    get root_path
    assert_response :not_found
    assert_select "h1", "Store not found"
  end

  test "when the platform can't be reached the store says so" do
    platform.unavailable = true

    get root_path
    assert_response :service_unavailable
    assert_select "h1", "We'll be right back"
  end

  test "a closed store can't be used even with a session" do
    sign_in_as users(:one)
    platform.add_tenant(slug: "closed-shop", status: "suspended")
    host! "closed-shop.localhost"

    get cart_path
    assert_response :service_unavailable
  end

  test "the health check doesn't depend on tenants" do
    platform.unavailable = true
    get rails_health_check_path
    assert_response :success
  end
end
