class ApplicationMailer < ActionMailer::Base
  FALLBACK_FROM = "from@example.com".freeze

  self.delivery_job = TenantMailDeliveryJob

  # The tenant's SendGrid sender address, if it has one
  default from: -> { Current.tenant&.integration(:sendgrid)&.setting(:from_email) || FALLBACK_FROM }
  layout "mailer"

  # Links in emails (password reset, product pages) point at the tenant's own domain.
  def default_url_options
    options = super
    Current.tenant&.primary_hostname ? options.merge(host: Current.tenant.primary_hostname) : options
  end
end
