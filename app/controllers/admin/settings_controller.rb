module Admin
  class SettingsController < BaseController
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

    private
      def settings_params
        params.expect(store_setting: [
          :support_email, :support_phone, :business_address,
          :delivery_fee, :free_delivery_threshold, :delivery_days,
          :min_order_amount, :accepting_orders, :closed_message, :announcement
        ])
      end
  end
end
