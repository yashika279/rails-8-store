# Emails for the store's own staff.
class AdminMailer < ApplicationMailer
  # Sent from Admin > Settings, to check that the store's email works.
  def test_email
    @user = params[:user]
    @store_name = Current.tenant&.name || "your store"
    mail to: @user.email_address, subject: "Test email from #{@store_name}"
  end
end
