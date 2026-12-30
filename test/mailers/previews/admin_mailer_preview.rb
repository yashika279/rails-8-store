class AdminMailerPreview < ActionMailer::Preview
  # http://localhost:3000/rails/mailers/admin_mailer/test_email
  def test_email
    AdminMailer.with(user: User.staff.first || User.first).test_email
  end
end
