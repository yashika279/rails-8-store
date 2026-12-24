# deliver_later for every mailer: Rails' delivery job, plus the tenant.
class TenantMailDeliveryJob < ActionMailer::MailDeliveryJob
  include TenantAwareJob
end
