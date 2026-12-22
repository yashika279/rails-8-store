# Tests never call the real platform: Platform.client is replaced by this fake
# before each test, with one active tenant ("Test Store") serving the hosts
# that integration and system tests use.
class FakePlatformClient
  TEST_HOSTS = %w[www.example.com example.com 127.0.0.1 localhost].freeze

  attr_accessor :unavailable

  def initialize
    @tenants = {}
    add_tenant(slug: "test-store", name: "Test Store", hostnames: TEST_HOSTS)
  end

  def add_tenant(slug:, name: slug.titleize, status: "active", hostnames: [ "#{slug}.localhost" ], integrations: {})
    tenant = Tenant.from_api(
      "slug" => slug, "name" => name, "status" => status, "database_name" => "store_#{slug.tr("-", "_")}",
      "domains" => hostnames.each_with_index.map { |hostname, i| { "hostname" => hostname, "primary" => i.zero? } },
      "owner" => { "name" => "Owner", "email" => "owner@#{slug}.test" },
      "integrations" => integrations
    )
    hostnames.each { |hostname| @tenants[hostname] = tenant }
    tenant
  end

  def tenant_for_host(hostname)
    raise Platform::Unavailable, "fake platform is down" if unavailable

    @tenants[hostname]
  end
end

module PlatformTestHelper
  extend ActiveSupport::Concern

  included do
    setup { Platform.client = FakePlatformClient.new }
  end

  def platform
    Platform.client
  end
end
