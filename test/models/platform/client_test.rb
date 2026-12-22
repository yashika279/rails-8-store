require "test_helper"

class Platform::ClientTest < ActiveSupport::TestCase
  R = Platform::Client::Response

  PAWS = {
    "slug" => "paws-threads", "name" => "Paws & Threads", "status" => "active", "database_name" => "store_paws_threads",
    "domains" => [ { "hostname" => "paws-threads.localhost", "primary" => true } ], "version" => "v1",
    "owner" => { "name" => "Riya", "email" => "riya@example.test" },
    "integrations" => { "razorpay" => { "settings" => { "key_id" => "rzp_test_1" }, "secrets" => { "key_secret" => "s3cret" }, "test_mode" => true } }
  }.freeze

  # Fake HTTP: records requests and answers from a block.
  setup do
    @requests = []
    @down = false
    @answer = ->(url, headers) do
      if url.include?("?hostname=paws-threads.localhost") then R.new(200, nil, { "tenants" => [ PAWS.slice("slug") ] })
      elsif url.include?("?hostname=") then R.new(200, nil, { "tenants" => [] })
      elsif url.end_with?("/tenants/paws-threads")
        headers["If-None-Match"] == %("v1") ? R.new(304, %("v1"), nil) : R.new(200, %("v1"), PAWS)
      else R.new(404, nil, { "error" => "Not found" })
      end
    end
    @client = Platform::Client.new(url: "http://platform.test/", token: "plat_token", transport: ->(url, headers) {
      @requests << [ url, headers ]
      raise Errno::ECONNREFUSED if @down
      @answer.call(url, headers)
    })
  end

  test "finds the tenant for a hostname, sending the token" do
    tenant = @client.tenant_for_host("Paws-Threads.localhost")

    assert_equal "Paws & Threads", tenant.name
    assert_equal [ "http://platform.test/api/v1/tenants?hostname=paws-threads.localhost",
                   "http://platform.test/api/v1/tenants/paws-threads" ], @requests.map(&:first)
    assert_equal "Bearer plat_token", @requests.first.last["Authorization"]
  end

  test "unknown hostnames give nil, and are cached too" do
    assert_nil @client.tenant_for_host("nope.localhost")
    assert_nil @client.tenant_for_host("nope.localhost")
    assert_equal 1, @requests.size
  end

  test "config is cached, then revalidated with its ETag after a while" do
    @client.tenant_for_host("paws-threads.localhost")
    @client.tenant_for_host("paws-threads.localhost")
    assert_equal 2, @requests.size

    travel Platform::Client::CONFIG_TTL + 1.second do
      assert_equal "Paws & Threads", @client.tenant("paws-threads").name
      assert_equal %("v1"), @requests.last.last["If-None-Match"]
      assert_equal 3, @requests.size # got a 304

      @client.tenant("paws-threads")
      assert_equal 3, @requests.size # fresh again
    end
  end

  test "keeps serving the last config while the platform is down" do
    @client.tenant_for_host("paws-threads.localhost")
    @down = true

    travel 10.minutes do
      assert_equal "Paws & Threads", @client.tenant_for_host("paws-threads.localhost").name
    end
  end

  test "raises Unavailable when the platform is down and nothing is cached" do
    @down = true
    assert_raises(Platform::Unavailable) { @client.tenant_for_host("paws-threads.localhost") }
  end

  test "a rejected token is reported clearly" do
    @answer = ->(*) { R.new(401, nil, { "error" => "Missing or invalid API token" }) }
    error = assert_raises(Platform::Unavailable) { @client.tenant_for_host("paws-threads.localhost") }
    assert_match "check PLATFORM_API_TOKEN", error.message
  end

  test "no token configured" do
    client = Platform::Client.new(url: "http://platform.test", token: nil, transport: ->(*) { flunk "should not call" })
    assert_raises(Platform::Unavailable) { client.tenant_for_host("paws-threads.localhost") }
  end

  test "unknown slug gives nil" do
    assert_nil @client.tenant("gone")
  end
end
