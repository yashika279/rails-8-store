class Current < ActiveSupport::CurrentAttributes
  attribute :session
  attribute :tenant # the store this request is for (see TenantResolution)
  attribute :store_setting # cached StoreSetting.current for this tenant
  delegate :user, to: :session, allow_nil: true

  # Another store's settings must never be reused.
  def tenant=(tenant)
    super
    self.store_setting = nil
  end
end
