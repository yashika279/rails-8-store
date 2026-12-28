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
end
