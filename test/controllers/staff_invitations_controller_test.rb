require "test_helper"

class StaffInvitationsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = users(:one)
    @admin.add_role(:admin)
  end

  def invitation_for(email, name: nil)
    invitation = StaffInvitation.create!(email_address: email, name: name, invited_by: @admin)
    [ invitation, invitation.acceptance_token ]
  end

  test "a new person creates their account and lands in the admin area" do
    invitation, token = invitation_for("new.person@example.com", name: "New Person")

    get staff_invitation_path(token)
    assert_response :success
    assert_select "#user_name[value='New Person']"

    assert_difference "User.count" do
      post accept_staff_invitation_path(token), params: { user: { name: "New Person", password: "s3cret-pass", password_confirmation: "s3cret-pass" } }
    end
    assert_redirected_to admin_root_path
    user = User.find_by!(email_address: "new.person@example.com")
    assert user.staff?
    assert invitation.reload.accepted_at

    follow_redirect!
    assert_response :success # signed in as staff
  end

  test "the email address can't be changed when accepting" do
    _, token = invitation_for("new.person@example.com")

    post accept_staff_invitation_path(token), params: { user: { email_address: "attacker@example.com", password: "s3cret-pass", password_confirmation: "s3cret-pass" } }
    assert_nil User.find_by(email_address: "attacker@example.com")
    assert User.find_by!(email_address: "new.person@example.com").staff?
  end

  test "shows the form again when the passwords don't match" do
    _, token = invitation_for("new.person@example.com")

    post accept_staff_invitation_path(token), params: { user: { password: "one-password", password_confirmation: "another" } }
    assert_response :unprocessable_content
    assert_select ".alert-danger", text: /Password confirmation doesn't match/
  end

  test "an existing customer signs in, comes back and joins" do
    customer = users(:two)
    _, token = invitation_for(customer.email_address)

    get staff_invitation_path(token)
    assert_select "a[href=?]", new_session_path(email_address: customer.email_address), text: "Sign in"

    post accept_staff_invitation_path(token)
    assert_not customer.reload.staff?, "not without signing in"

    post session_path, params: { email_address: customer.email_address, password: "password" }
    assert_redirected_to staff_invitation_url(token)

    post accept_staff_invitation_path(token)
    assert_redirected_to admin_root_path
    assert customer.reload.staff?
  end

  test "signed in as someone else, the invitation can't be used" do
    _, token = invitation_for(users(:two).email_address)
    sign_in_as @admin

    get staff_invitation_path(token)
    assert_select ".alert-warning", text: /signed in as one@example.com/

    post accept_staff_invitation_path(token)
    assert_not users(:two).reload.staff?
  end

  test "a blocked customer can't join" do
    customer = users(:two)
    customer.block!
    _, token = invitation_for(customer.email_address)

    post accept_staff_invitation_path(token)
    assert_not customer.reload.staff?
  end

  test "bad, used, expired or cancelled links" do
    get staff_invitation_path("made-up")
    assert_response :not_found
    assert_select "h1", text: "This invitation link doesn't work"

    invitation, token = invitation_for("new.person@example.com")
    travel(StaffInvitation::VALID_FOR + 1.minute) do
      get staff_invitation_path(token)
      assert_response :not_found
    end

    invitation.destroy!
    post accept_staff_invitation_path(token), params: { user: { password: "s3cret-pass", password_confirmation: "s3cret-pass" } }
    assert_response :not_found
    assert_nil User.find_by(email_address: "new.person@example.com")
  end
end
