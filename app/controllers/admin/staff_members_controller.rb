module Admin
  class StaffMembersController < BaseController
    def index
      @staff = User.staff.order(:created_at)
      @last_seen = Session.where(user_id: @staff.select(:id)).group(:user_id).maximum(:updated_at)
      @invitations = StaffInvitation.pending.includes(:invited_by).order(created_at: :desc)
      @invitation = StaffInvitation.new
    end

    # Takes away staff access; the account stays, as a customer account.
    def destroy
      member = User.staff.find(params[:id])

      if (reason = removal_blocked_because(member))
        redirect_to admin_staff_members_path, alert: reason
      else
        member.remove_role(:admin)
        redirect_to admin_staff_members_path, notice: "#{member.name.presence || member.email_address} no longer has staff access."
      end
    end

    private
      def removal_blocked_because(member)
        if member == current_user
          "You can't remove your own access."
        elsif member.store_owner?
          "The store owner always keeps access."
        elsif User.staff.count <= 1
          "A store needs at least one staff member."
        end
      end
  end
end
