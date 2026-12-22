# The platform console (super-app), which owns the list of tenants and their
# config. See Platform::Client.
module Platform
  # The platform can't be reached and we have no cached copy to fall back on.
  class Unavailable < StandardError; end

  mattr_writer :client

  def self.client
    @@client ||= Client.new(url: Rails.configuration.x.platform.url, token: Rails.configuration.x.platform.token)
  end
end
