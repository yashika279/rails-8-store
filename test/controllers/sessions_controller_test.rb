require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  setup { @user = User.take }

  test "new" do
    get new_session_path
    assert_response :success
  end

  test "create with valid credentials" do
    post session_path, params: { email_address: @user.email_address, password: "password" }

    assert_redirected_to root_path
    assert cookies[:session_id]
  end

  test "create with invalid credentials" do
    post session_path, params: { email_address: @user.email_address, password: "wrong" }

    assert_redirected_to new_session_path
    assert_nil cookies[:session_id]
  end

  test "a blocked customer can't sign in" do
    @user.update!(blocked_at: Time.current)
    post session_path, params: { email_address: @user.email_address, password: "password" }

    assert_redirected_to new_session_path
    assert_equal "This account has been blocked. Please contact the store.", flash[:alert]
    assert_empty @user.sessions
  end

  test "a session stops working once its user is blocked" do
    user = users(:two)
    sign_in_as user
    get profile_path
    assert_response :success

    user.update_column(:blocked_at, Time.current) # even if a session row were left behind
    get profile_path
    assert_redirected_to new_session_path
  end

  test "destroy" do
    sign_in_as(User.take)

    delete session_path

    assert_redirected_to new_session_path
    assert_empty cookies[:session_id]
  end
end
