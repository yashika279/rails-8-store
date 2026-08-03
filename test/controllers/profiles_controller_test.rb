require "test_helper"

class ProfilesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    post session_path, params: { email_address: @user.email_address, password: "password" }
  end

  test "should get show" do
    get profile_url
    assert_response :success
  end

  test "should get edit" do
    get edit_profile_url
    assert_response :success
  end

  test "should update profile name and phone" do
    patch profile_url, params: {
      user: { name: "Updated Name", phone: "7777777777", email_address: @user.email_address }
    }
    assert_redirected_to profile_path
    @user.reload
    assert_equal "Updated Name", @user.name
    assert_equal "7777777777", @user.phone
  end
end
