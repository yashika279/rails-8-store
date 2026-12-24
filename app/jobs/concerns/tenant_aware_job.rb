# A job remembers which tenant enqueued it and runs in that tenant's
# database, with Current.tenant set (so mailers know the store's name,
# domain and sender address). Jobs for a store that has since closed are
# dropped.
module TenantAwareJob
  extend ActiveSupport::Concern

  included do
    attr_accessor :tenant_slug

    around_perform :run_for_tenant
  end

  def serialize
    super.merge("tenant_slug" => tenant_slug || Current.tenant&.slug)
  end

  def deserialize(job_data)
    super
    self.tenant_slug = job_data["tenant_slug"]
  end

  private
    def run_for_tenant(&block)
      return block.call if tenant_slug.blank? # enqueued outside any store (e.g. from a rake task)

      tenant = Platform.client.tenant(tenant_slug)
      unless tenant&.active?
        Rails.logger.warn("[jobs] dropped #{self.class.name}: store #{tenant_slug} is #{tenant&.status || "unknown"}")
        return
      end

      Current.set(tenant: tenant) { TenantDatabase.with(tenant, &block) }
    end
end
