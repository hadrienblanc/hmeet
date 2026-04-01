require "livekit"

LIVEKIT_API_KEY = ENV.fetch("LIVEKIT_API_KEY")
LIVEKIT_API_SECRET = ENV.fetch("LIVEKIT_API_SECRET")
LIVEKIT_URL = ENV.fetch("LIVEKIT_URL", "ws://localhost:7880")
LIVEKIT_HOST = ENV.fetch("LIVEKIT_HOST", "http://localhost:7880")
