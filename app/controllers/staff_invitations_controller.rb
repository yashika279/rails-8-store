# Where the link in a staff invitation email lands (see Admin::StaffInvitationsController).
class StaffInvitationsController < ApplicationController
  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes, only: :accept, with: -> { redirect_to root_path, alert: "Try again later." }

  before_action :set_invitation

  def show
    @user = @invitation.existing_user || User.new(email_address: @invitation.email_address, name: @invitation.name)
    # Existing account: come back here after signing in.
    session[:return_to_after_authenticating] = request.url if @user.persisted? && !authenticated?
  end

  def accept
    user = @invitation.existing_user
    if user
      accept_as_existing(user)
    else
      accept_with_new_account
    end
  end

  private
    def set_invitation
      @invitation = StaffInvitation.find_by_token(params[:token])
      render :invalid, status: :not_found unless @invitation
    end

    # Someone who already shops here: they prove it's them by being signed in.
    def accept_as_existing(user)
      if user.blocked?
        redirect_to staff_invitation_path(params[:token]), alert: "This account is blocked. Ask the store owner for help."
      elsif authenticated? && Current.user == user
        @invitation.accept!(user)
        redirect_to admin_root_path, notice: "Welcome to the team!"
      else
        redirect_to staff_invitation_path(params[:token])
      end
    end

    # The email link proves they own the address, so the account can be made here.
    def accept_with_new_account
      @user = User.new(params.expect(user: [ :name, :password, :password_confirmation ]))
      @user.email_address = @invitation.email_address

      if @user.save
        @invitation.accept!(@user)
        terminate_session if authenticated?
        start_new_session_for @user
        redirect_to admin_root_path, notice: "Welcome to the team!"
      else
        render :show, status: :unprocessable_content
      end
    end
end
