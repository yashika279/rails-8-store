require "test_helper"

class Admin::StaffControllerTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  setup do
    @admin = users(:one)
    @admin.add_role(:admin)
    @customer = users(:two)
  end

  test "customers can't get in" do
    sign_in_as @customer
    get admin_staff_members_path
    assert_redirected_to root_path

    post admin_staff_invitations_path, params: { staff_invitation: { email_address: "x@example.com" } }
    assert_equal 0, StaffInvitation.count
  end

  test "lists the team and pending invitations" do
    owner = User.create!(email_address: "owner@test-store.test", password: "password", name: "Store Owner")
    owner.add_role(:admin)
    StaffInvitation.create!(email_address: "new.person@example.com", invited_by: owner)
    sign_in_as @admin
    get admin_staff_members_path

    assert_response :success
    assert_select "title", /Staff · Admin/
    assert_select "##{dom_id(owner)}", text: /Owner/ do
      assert_select "button", text: "Remove", count: 0
    end
    assert_select "##{dom_id(@admin)}", text: /You/ do
      assert_select "button", text: "Remove", count: 0
    end
    assert_select "#pending-invitations", text: /new.person@example.com/
  end

  test "invites someone by email" do
    sign_in_as @admin

    assert_enqueued_emails 1 do
      post admin_staff_invitations_path, params: { staff_invitation: { email_address: "New.Person@example.com", name: "New Person" } }
    end
    assert_redirected_to admin_staff_members_path
    assert_equal "Invitation sent to new.person@example.com.", flash[:notice]
    assert_equal @admin, StaffInvitation.last.invited_by
  end

  test "explains why an invitation can't be sent" do
    sign_in_as @admin

    assert_no_enqueued_emails do
      post admin_staff_invitations_path, params: { staff_invitation: { email_address: @admin.email_address } }
    end
    assert_match "already belongs to a staff member", flash[:alert]
  end

  test "resends and cancels" do
    invitation = StaffInvitation.create!(email_address: "new.person@example.com", invited_by: @admin)
    sign_in_as @admin

    assert_enqueued_emails 1 do
      post resend_admin_staff_invitation_path(invitation)
    end

    delete admin_staff_invitation_path(invitation)
    assert_not StaffInvitation.exists?(invitation.id)
  end

  test "removes a staff member's access but keeps their account" do
    @customer.add_role(:admin)
    sign_in_as @admin

    delete admin_staff_member_path(@customer)
    assert_redirected_to admin_staff_members_path
    assert_not @customer.reload.staff?
  end

  test "can't remove yourself or the owner" do
    owner = User.create!(email_address: "owner@test-store.test", password: "password")
    owner.add_role(:admin)
    sign_in_as @admin

    delete admin_staff_member_path(@admin)
    assert_equal "You can't remove your own access.", flash[:alert]

    delete admin_staff_member_path(owner)
    assert_equal "The store owner always keeps access.", flash[:alert]
    assert owner.reload.staff?
    assert @admin.reload.staff?
  end
end
