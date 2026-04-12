require "livekit"

Rails.application.config.livekit = ActiveSupport::OrderedOptions.new.tap do |config|
  config.api_key = ENV.fetch("LIVEKIT_API_KEY")
  config.api_secret = ENV.fetch("LIVEKIT_API_SECRET")
  config.url = ENV.fetch("LIVEKIT_URL", "ws://localhost:7880")
  config.host = ENV.fetch("LIVEKIT_HOST", "http://localhost:7880")
end
