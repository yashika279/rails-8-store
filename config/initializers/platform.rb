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
