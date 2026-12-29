require "test_helper"

class StaffInvitationTest < ActiveSupport::TestCase
  setup do
    @admin = users(:one)
    @admin.add_role(:admin)
  end

  def invite(email = "new.person@example.com")
    StaffInvitation.create!(email_address: email, invited_by: @admin)
  end

  test "the token finds the invitation until it expires, is accepted or is cancelled" do
    invitation = invite
    token = invitation.acceptance_token
    assert_equal invitation, StaffInvitation.find_by_token(token)

    travel StaffInvitation::VALID_FOR + 1.minute do
      assert_nil StaffInvitation.find_by_token(token)
    end

    invitation.destroy!
    assert_nil StaffInvitation.find_by_token(token)
    assert_nil StaffInvitation.find_by_token("made-up")
  end

  test "an accepted invitation's link stops working" do
    invitation = invite(users(:two).email_address)
    token = invitation.acceptance_token

    invitation.accept!(users(:two))
    assert users(:two).staff?
    assert_nil StaffInvitation.find_by_token(token)
  end

  test "can't accept for someone else" do
    invitation = invite
    assert_raises(ArgumentError) { invitation.accept!(users(:two)) }
    assert_not users(:two).staff?
  end

  test "no invitations for existing staff or a second open one" do
    assert_not StaffInvitation.new(email_address: " ONE@example.com ", invited_by: @admin).valid?

    invite
    duplicate = StaffInvitation.new(email_address: "New.Person@example.com", invited_by: @admin)
    assert_not duplicate.valid?
    assert_match "already been invited", duplicate.errors.full_messages.to_sentence
  end
end
