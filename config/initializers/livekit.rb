require "livekit"

LIVEKIT_API_KEY = ENV.fetch("LIVEKIT_API_KEY", "devkey")
LIVEKIT_API_SECRET = ENV.fetch("LIVEKIT_API_SECRET", "secret")
LIVEKIT_URL = ENV.fetch("LIVEKIT_URL", "ws://localhost:7880")
