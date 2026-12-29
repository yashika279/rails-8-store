class StaffMailerPreview < ActionMailer::Preview
  # http://localhost:3000/rails/mailers/staff_mailer/invitation
  def invitation
    invitation = StaffInvitation.last || StaffInvitation.new(email_address: "new.person@example.com", invited_by: User.staff.first)
    StaffMailer.with(invitation: invitation, token: "preview-token").invitation
  end
end
