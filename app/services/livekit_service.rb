class LivekitService
  def self.create_token(room_name:, participant_name:, participant_identity:)
    token = LiveKit::AccessToken.new(
      api_key: config.api_key,
      api_secret: config.api_secret,
      ttl: 4 * 60 * 60 # 4 hours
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
    config.url
  end

  # Start recording audio for a room
  def self.start_recording(room_name:)
    output = LiveKit::Proto::EncodedFileOutput.new(
      file_type: LiveKit::Proto::EncodedFileType::OGG,
      filepath: "/recordings/#{room_name}_{time}.ogg"
    )
    egress_client.start_room_composite_egress(room_name, output, audio_only: true)
  end

  # Stop a specific recording
  def self.stop_recording(egress_id:)
    egress_client.stop_egress(egress_id)
  end

  # List active recordings for a room
  def self.list_recordings(room_name:)
    egress_client.list_egress(room_name: room_name)
  end

  def self.egress_client
    @egress_client ||= LiveKit::EgressServiceClient.new(
      config.host,
      api_key: config.api_key,
      api_secret: config.api_secret
    )
  end

  def self.config
    Rails.application.config.livekit
  end
end
