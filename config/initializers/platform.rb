# Where the store gets tenant config from: the platform console's API
# (super-app). Locally, put the token from the platform's seeds in .env:
#
#   PLATFORM_API_URL=http://localhost:3001
#   PLATFORM_API_TOKEN=plat_...
#
# In production set both as secrets (the token can read integration keys).
Rails.application.config.x.platform.url = ENV.fetch("PLATFORM_API_URL", "http://localhost:3001")
Rails.application.config.x.platform.token =
  ENV["PLATFORM_API_TOKEN"].presence || Rails.application.credentials.dig(:platform, :api_token)

# Shared secret the platform sends when it asks the store to set up a tenant
# (POST /internal/tenants/:slug/provision). Set STORE_PROVISIONING_TOKEN to the
# same long random value in both apps in production. Development uses a fixed
# value so the two apps work together out of the box.
Rails.application.config.x.provisioning_token =
  ENV["STORE_PROVISIONING_TOKEN"].presence || (Rails.env.development? ? "dev-only-provisioning-token" : nil)
