class ApplicationMailer < ActionMailer::Base
  FALLBACK_FROM = "from@example.com".freeze

  self.delivery_job = TenantMailDeliveryJob

  # "Store Name <the tenant's SendGrid sender address>"; replies go to the store's support email.
  default from: -> { email_address_with_name(Current.tenant&.integration(:sendgrid)&.setting(:from_email) || FALLBACK_FROM, Current.tenant&.name) },
          reply_to: -> { StoreSetting.current.support_email if Current.tenant }
  layout "mailer"

  # Each store sends with its own SendGrid account, when one is set up.
  after_action :deliver_through_sendgrid

  # Whether emails really go out through SendGrid here: always in production;
  # in development only with SENDGRID_DELIVERY=on, so seed keys stay unused.
  def self.sendgrid_enabled?
    Rails.configuration.x.sendgrid_delivery == true
  end

  # The store's SendGrid integration, if its emails go out through it.
  def self.sendgrid_for(tenant)
    integration = tenant&.integration(:sendgrid)
    integration if sendgrid_enabled? && integration&.secret(:api_key).present?
  end

  # Links in emails (password reset, product pages) point at the tenant's own domain.
  def default_url_options
    options = super
    Current.tenant&.primary_hostname ? options.merge(host: Current.tenant.primary_hostname) : options
  end

  private
    def deliver_through_sendgrid
      return unless self.class.sendgrid_enabled?

      if (sendgrid = self.class.sendgrid_for(Current.tenant))
        message.delivery_method(SendgridDelivery, api_key: sendgrid.secret(:api_key), sandbox: sendgrid.test_mode?)
      else
        Rails.logger.warn("[mail] #{Current.tenant&.slug || "no store"} has no SendGrid integration; using the default delivery method")
      end
    end
end
