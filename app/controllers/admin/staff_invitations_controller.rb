module Admin
  class StaffInvitationsController < BaseController
    def create
      @invitation = StaffInvitation.new(params.expect(staff_invitation: [ :email_address, :name ]))
      @invitation.invited_by = current_user

      if @invitation.save
        @invitation.send_email
        redirect_to admin_staff_members_path, notice: "Invitation sent to #{@invitation.email_address}."
      else
        redirect_to admin_staff_members_path, alert: @invitation.errors.full_messages.to_sentence
      end
    end

    # A fresh link, valid for another week.
    def resend
      invitation = StaffInvitation.pending.find(params[:id])
      invitation.touch
      invitation.send_email
      redirect_to admin_staff_members_path, notice: "Invitation sent to #{invitation.email_address} again."
    end

    def destroy
      invitation = StaffInvitation.pending.find(params[:id])
      invitation.destroy!
      redirect_to admin_staff_members_path, notice: "Invitation for #{invitation.email_address} cancelled. Its link no longer works."
    end
  end
end
