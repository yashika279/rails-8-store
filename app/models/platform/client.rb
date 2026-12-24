require "net/http"

module Platform
  # Reads tenant config from the platform API and keeps it in memory, so most
  # requests don't call the platform at all:
  #
  # * hostname -> tenant slug is cached for HOSTNAME_TTL (unknown hosts too);
  # * a tenant's config is rechecked after CONFIG_TTL with If-None-Match, so
  #   an unchanged config costs one small 304 response.
  #
  # If the platform is down, the last known config keeps being used. Only
  # when there is none does Platform::Unavailable reach the caller.
  class Client
    HOSTNAME_TTL = 1.minute
    CONFIG_TTL = 30.seconds
    MAX_CACHED_HOSTNAMES = 1_000 # random Host headers must not grow memory forever
    TIMEOUT = 3 # seconds

    Response = Data.define(:status, :etag, :body)
    Entry = Data.define(:value, :etag, :fetched_at)

    def initialize(url:, token:, transport: nil)
      @url = url.to_s.chomp("/")
      @token = token
      @transport = transport || method(:http_get)
      @slugs = {}
      @configs = {}
      @lock = Mutex.new
    end

    # The Tenant serving this hostname, or nil if no tenant uses it.
    def tenant_for_host(hostname)
      slug = slug_for(hostname.to_s.downcase)
      slug && tenant(slug)
    end

    # Every tenant (without integrations), straight from the platform; for
    # rake tasks such as tenants:migrate.
    def tenants
      response = get("/api/v1/tenants")
      unexpected!(response) unless response.status == 200
      response.body.fetch("tenants").map { Tenant.from_api(it) }
    end

    # A tenant's full config, or nil if the platform doesn't know the slug.
    def tenant(slug)
      cached(@configs, slug, CONFIG_TTL) do |stale|
        response = get("/api/v1/tenants/#{ERB::Util.url_encode(slug)}", etag: stale&.etag)
        case response.status
        when 200 then Entry.new(Tenant.from_api(response.body), response.etag, now)
        when 304 then stale.with(fetched_at: now)
        when 404 then Entry.new(nil, nil, now)
        else unexpected!(response)
        end
      end
    end

    private
      def slug_for(hostname)
        @lock.synchronize { @slugs.clear if @slugs.size >= MAX_CACHED_HOSTNAMES }

        cached(@slugs, hostname, HOSTNAME_TTL) do
          response = get("/api/v1/tenants?hostname=#{ERB::Util.url_encode(hostname)}")
          unexpected!(response) unless response.status == 200
          Entry.new(response.body.fetch("tenants").first&.fetch("slug"), nil, now)
        end
      end

      # Returns the cached value while fresh; otherwise refreshes it, falling
      # back to the stale value if the platform can't be reached.
      def cached(store, key, ttl)
        stale = @lock.synchronize { store[key] }
        return stale.value if stale && stale.fetched_at > now - ttl

        fresh = yield(stale)
        @lock.synchronize { store[key] = fresh }
        fresh.value
      rescue Unavailable => error
        raise unless stale

        Rails.logger.warn("[platform] #{error.message}; using config from #{stale.fetched_at}")
        stale.value
      end

      def get(path, etag: nil)
        raise Unavailable, "PLATFORM_API_TOKEN is not set" if @token.blank?

        headers = { "Authorization" => "Bearer #{@token}", "Accept" => "application/json" }
        headers["If-None-Match"] = etag if etag
        @transport.call("#{@url}#{path}", headers)
      rescue SystemCallError, IOError, Timeout::Error, SocketError, OpenSSL::SSL::SSLError, JSON::ParserError => error
        raise Unavailable, "platform request failed: #{error.class}: #{error.message}"
      end

      def http_get(url, headers)
        uri = URI(url)
        response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                                   open_timeout: TIMEOUT, read_timeout: TIMEOUT) do |http|
          http.get(uri.request_uri, headers)
        end
        body = response.body.present? && response.code != "304" ? JSON.parse(response.body) : nil
        Response.new(status: response.code.to_i, etag: response["ETag"], body: body)
      end

      def unexpected!(response)
        hint = response.status == 401 ? " (check PLATFORM_API_TOKEN)" : ""
        raise Unavailable, "platform answered #{response.status}#{hint}"
      end

      def now
        Time.current
      end
  end
end
