# Every request is for one tenant's store, found by its hostname (e.g.
# paws-threads.localhost). Runs before anything else, so an unknown or closed
# store never reaches sign-in, carts or orders.
module TenantResolution
  extend ActiveSupport::Concern

  included do
    prepend_before_action :resolve_tenant
    helper_method :current_tenant
  end

  private
    def current_tenant
      Current.tenant
    end

    def resolve_tenant
      tenant = Platform.client.tenant_for_host(request.host)

      if tenant.nil? || tenant.archived?
        render_tenant_page :not_found, status: :not_found
      elsif !tenant.active?
        @tenant = tenant
        render_tenant_page :closed, status: :service_unavailable
      else
        Current.tenant = tenant
      end
    rescue Platform::Unavailable => error
      Rails.logger.error("[platform] #{error.message}")
      render_tenant_page :unavailable, status: :service_unavailable
    end

    def render_tenant_page(page, status:)
      render "tenants/#{page}", layout: "tenant_page", status: status
    end
end
