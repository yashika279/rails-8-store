# Finds the tenant for each request's hostname and, if its store is open,
# runs the whole request (controllers, Active Storage, Action Text) against
# that tenant's database. Controllers read the result from the env (see
# TenantResolution), so the lookup happens once per request.
#
# Loaded at boot (config/application.rb), so it isn't reloaded in
# development; the classes it calls (Platform, TenantDatabase) are.
class TenantMiddleware
  TENANT = "store.tenant"
  PLATFORM_ERROR = "store.platform_error"

  def initialize(app)
    @app = app
  end

  def call(env)
    begin
      tenant = Platform.client.tenant_for_host(ActionDispatch::Request.new(env).host)
    rescue Platform::Unavailable => error
      env[PLATFORM_ERROR] = error
      return @app.call(env)
    end

    env[TENANT] = tenant
    return @app.call(env) unless tenant&.active?

    Current.tenant = tenant
    TenantDatabase.with(tenant) { @app.call(env) }
  end
end
