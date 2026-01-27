class LivekitService
  def self.create_token(room_name:, participant_name:, participant_identity:)
    token = LiveKit::AccessToken.new(
      api_key: LIVEKIT_API_KEY,
      api_secret: LIVEKIT_API_SECRET
    )

    token.identity = participant_identity
    token.name = participant_name
    token.video_grant = LiveKit::VideoGrant.new(
      roomJoin: true,
      room: room_name,
      canPublish: true,
      canSubscribe: true
    )

    token.to_jwt
  end

  def self.ws_url
    LIVEKIT_URL
  end
end
