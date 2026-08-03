class ProfilesController < ApplicationController
  before_action :require_authentication

  def show
    @user = Current.user
  end

  def edit
    @user = Current.user
  end

  def update
    @user = Current.user
    attrs = user_params

    # Allow password update only when a new password is provided
    if attrs[:password].blank?
      attrs = attrs.except(:password, :password_confirmation)
    end

    if @user.update(attrs)
      redirect_to profile_path, notice: "Profile updated successfully"
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def user_params
    params.require(:user).permit(
      :name,
      :phone,
      :email_address,
      :password,
      :password_confirmation
    )
  end
end
