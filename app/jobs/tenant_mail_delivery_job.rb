# deliver_later for every mailer: Rails' delivery job, plus the tenant.
class TenantMailDeliveryJob < ActionMailer::MailDeliveryJob
  include TenantAwareJob

  # SendGrid rate limits and outages pass; a bad key or address won't.
  retry_on SendgridDelivery::TemporaryError, wait: :polynomially_longer, attempts: 5
end
