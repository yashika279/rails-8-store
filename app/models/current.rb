class Current < ActiveSupport::CurrentAttributes
  attribute :session
  attribute :tenant # the store this request is for (see TenantResolution)
  delegate :user, to: :session, allow_nil: true
end
