# Every request is for one tenant's store, found by its hostname (e.g.
# paws-threads.localhost). Runs before any other action, so an unknown or
# closed store never reaches sign-in, carts or orders.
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

    # TenantMiddleware already looked the tenant up and, for an open store,
    # switched to its database; this only decides what to render.
    def resolve_tenant
      if (error = request.env[TenantMiddleware::PLATFORM_ERROR])
        Rails.logger.error("[platform] #{error.message}")
        return render_tenant_page(:unavailable, status: :service_unavailable)
      end

      tenant = request.env[TenantMiddleware::TENANT]
      if tenant.nil? || tenant.archived?
        render_tenant_page :not_found, status: :not_found
      elsif !tenant.active?
        @tenant = tenant
        render_tenant_page :closed, status: :service_unavailable
      end
    end

    def render_tenant_page(page, status:)
      render "tenants/#{page}", layout: "tenant_page", status: status
    end
end
