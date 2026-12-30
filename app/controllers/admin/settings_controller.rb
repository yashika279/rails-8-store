module Admin
  class SettingsController < BaseController
    rate_limit to: 5, within: 10.minutes, only: :test_email,
               with: -> { redirect_to admin_settings_path, alert: "Too many test emails. Try again in a few minutes." }

    before_action :set_email_setup, only: %i[ show update ]

    def show
      @settings = StoreSetting.current
    end

    def update
      @settings = StoreSetting.current
      if @settings.update(settings_params)
        redirect_to admin_settings_path, notice: "Settings saved."
      else
        render :show, status: :unprocessable_content
      end
    end

    # Sends a test email to the signed-in admin, right away, so SendGrid's answer can be shown.
    def test_email
      sendgrid = ApplicationMailer.sendgrid_for(Current.tenant)
      return redirect_to admin_settings_path, alert: "Emails aren't set up for this store yet." unless sendgrid

      AdminMailer.with(user: Current.user).test_email.deliver_now
      redirect_to admin_settings_path, notice: sendgrid.test_mode? ?
        "SendGrid accepted the test email. Email is in test mode, so nothing was delivered." :
        "Test email sent to #{Current.user.email_address}. It can take a minute to arrive."
    rescue SendgridDelivery::Error => error
      redirect_to admin_settings_path, alert: "The test email couldn't be sent. #{error.message}"
    end

    private
      def set_email_setup
        @sendgrid = Current.tenant.integration(:sendgrid)
        @sending_enabled = ApplicationMailer.sendgrid_enabled?
      end

      def settings_params
        params.expect(store_setting: [
          :support_email, :support_phone, :business_address,
          :delivery_fee, :free_delivery_threshold, :delivery_days,
          :min_order_amount, :accepting_orders, :closed_message, :announcement
        ])
      end
  end
end
