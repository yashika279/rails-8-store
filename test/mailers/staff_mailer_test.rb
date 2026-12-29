require "test_helper"

class StaffMailerTest < ActionMailer::TestCase
  test "invitation links to the acceptance page" do
    users(:one).update!(name: "Test User")
    invitation = StaffInvitation.create!(email_address: "new.person@example.com", name: "New", invited_by: users(:one))
    mail = StaffMailer.with(invitation: invitation, token: "the-token").invitation

    assert_equal [ "new.person@example.com" ], mail.to
    assert_match "You're invited to help run", mail.subject
    assert_match "/invitations/the-token", mail.text_part.body.to_s
    assert_match "Test User has invited you", mail.html_part.body.to_s
  end
end
