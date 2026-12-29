class StaffMailer < ApplicationMailer
  def invitation
    @invitation = params[:invitation]
    @url = staff_invitation_url(params[:token])
    @store_name = Current.tenant&.name || "our store"
    mail to: @invitation.email_address, subject: "You're invited to help run #{@store_name}"
  end
end
