# The client store serving the current request, as described by the platform
# console (see Platform::Client). Read-only; set as Current.tenant.
class Tenant
  # A third-party service the tenant has switched on, e.g. tenant.integration(:razorpay).
  class Integration
    attr_reader :provider, :settings

    def initialize(provider, data)
      @provider = provider
      @settings = data.fetch("settings", {}).freeze
      @secrets = data.fetch("secrets", {}).freeze
      @test_mode = data.fetch("test_mode", false)
    end

    def setting(key) = settings[key.to_s]
    def secret(key) = @secrets[key.to_s]
    def test_mode? = @test_mode

    def inspect
      "#<#{self.class.name} #{provider} settings: #{settings.keys} secrets: [FILTERED]>"
    end
    alias to_s inspect
  end

  attr_reader :slug, :name, :status, :database_name, :hostnames, :primary_hostname,
              :owner_name, :owner_email, :version

  def self.from_api(data)
    new(data)
  end

  def initialize(data)
    @slug = data.fetch("slug")
    @name = data.fetch("name")
    @status = data.fetch("status")
    @database_name = data.fetch("database_name")
    domains = data.fetch("domains", [])
    @hostnames = domains.map { it["hostname"] }.freeze
    @primary_hostname = domains.find { it["primary"] }&.fetch("hostname")
    @owner_name, @owner_email = data.fetch("owner", {}).values_at("name", "email")
    @version = data["version"]
    # The platform only sends integrations for active tenants
    @integrations = data.fetch("integrations", {}).to_h { |provider, config| [ provider, Integration.new(provider, config) ] }.freeze
  end

  def active? = status == "active"
  def archived? = status == "archived"

  def integration(provider)
    @integrations[provider.to_s]
  end

  def integrations
    @integrations.values
  end

  def inspect
    "#<#{self.class.name} #{slug} (#{status})>"
  end
  alias to_s inspect
end
