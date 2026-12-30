require "test_helper"

class Admin::SettingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = users(:one)
    @admin.add_role(:admin)
  end

  test "customers can't get in" do
    sign_in_as users(:two)
    get admin_settings_path
    assert_redirected_to root_path

    patch admin_settings_path, params: { store_setting: { accepting_orders: "0" } }
    assert StoreSetting.current.accepting_orders?
  end

  test "shows the defaults before anything is saved" do
    sign_in_as @admin
    get admin_settings_path

    assert_response :success
    assert_select "title", /Settings · Admin/
    assert_select "#store_setting_accepting_orders[checked]"
    assert_select "#store_setting_delivery_days[value='4']"
  end

  test "saves the settings and the shop uses them" do
    sign_in_as @admin

    assert_difference "StoreSetting.count" do
      patch admin_settings_path, params: { store_setting: {
        delivery_fee: "40", free_delivery_threshold: "499", delivery_days: "2",
        announcement: "Diwali sale", support_email: "help@example.com", accepting_orders: "1"
      } }
    end
    assert_redirected_to admin_settings_path

    get products_path
    assert_select ".store-notice", text: "Diwali sale"
    assert_select ".site-footer a[href='mailto:help@example.com']"
    assert_select ".site-footer", text: /FREE delivery over ₹499.00/

    # A second save updates the same row
    assert_no_difference "StoreSetting.count" do
      patch admin_settings_path, params: { store_setting: { accepting_orders: "0", closed_message: "Back soon" } }
    end
    get products_path
    assert_select ".store-notice-closed", text: /Back soon/
  end

  test "shows what's wrong" do
    sign_in_as @admin
    patch admin_settings_path, params: { store_setting: { delivery_fee: "-5", support_email: "nope" } }

    assert_response :unprocessable_content
    assert_select ".alert-danger", text: /Delivery fee must be greater than or equal to 0/
    assert_select ".alert-danger", text: /Support email is invalid/
  end

  test "email panel says when emails aren't set up" do
    sign_in_as @admin
    get admin_settings_path

    assert_select "#email-settings .badge", "Not set up"
    assert_select "#email-settings button", count: 0

    post test_email_admin_settings_path
    assert_redirected_to admin_settings_path
    assert_equal "Emails aren't set up for this store yet.", flash[:alert]
  end

  test "sends a test email to the admin through the store's SendGrid" do
    connect_sendgrid
    StoreSetting.create!(support_email: "help@example.com")
    sign_in_as @admin

    with_sendgrid_delivery do
      get admin_settings_path
      assert_select "#email-settings .badge", "Sending"
      assert_select "#email-settings", /orders@test-store\.test/
      assert_select "#email-settings", /help@example\.com/

      sent = nil
      stubbing(SendgridDelivery, :post, ->(json, _key) { sent = JSON.parse(json); [ 202, "" ] }) do
        post test_email_admin_settings_path
      end

      assert_redirected_to admin_settings_path
      assert_match "Test email sent to #{@admin.email_address}", flash[:notice]
      assert_equal @admin.email_address, sent.dig("personalizations", 0, "to", 0, "email")
      assert_equal "Test email from Test Store", sent["subject"]
    end
  end

  test "shows SendGrid's reason when the test email is refused" do
    connect_sendgrid
    sign_in_as @admin

    with_sendgrid_delivery do
      stubbing(SendgridDelivery, :post, [ 401, { errors: [ { message: "Bad key" } ] }.to_json ]) do
        post test_email_admin_settings_path
      end
    end

    assert_match "The test email couldn't be sent", flash[:alert]
    assert_match "Bad key", flash[:alert]
  end

  test "test mode is explained" do
    connect_sendgrid(test_mode: true)
    sign_in_as @admin

    with_sendgrid_delivery do
      get admin_settings_path
      assert_select "#email-settings .badge", "Test mode"

      stubbing(SendgridDelivery, :post, [ 202, "" ]) { post test_email_admin_settings_path }
      assert_match "nothing was delivered", flash[:notice]
    end
  end

  test "no test button where real sending is switched off" do
    connect_sendgrid
    sign_in_as @admin
    get admin_settings_path

    assert_select "#email-settings .badge", "Sending"
    assert_select "#email-settings button", count: 0
    assert_select "#email-settings code", "SENDGRID_DELIVERY=on"
  end

  private
    def connect_sendgrid(test_mode: false)
      platform.add_tenant(slug: "test-store", name: "Test Store", hostnames: FakePlatformClient::TEST_HOSTS, integrations: {
        "sendgrid" => { "settings" => { "from_email" => "orders@test-store.test" },
                        "secrets" => { "api_key" => "SG.test-store" }, "test_mode" => test_mode }
      })
    end

    def with_sendgrid_delivery
      Rails.configuration.x.sendgrid_delivery = true
      yield
    ensure
      Rails.configuration.x.sendgrid_delivery = nil
    end
end
