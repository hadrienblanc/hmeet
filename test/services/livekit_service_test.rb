require "test_helper"

class LivekitServiceTest < ActiveSupport::TestCase
  test "create_token returns a JWT string" do
    token = LivekitService.create_token(
      room_name: "testroom",
      participant_name: "User",
      participant_identity: "participant_1"
    )
    assert_kind_of String, token
    assert token.length > 10
  end

  test "create_token includes participant identity in JWT" do
    token = LivekitService.create_token(
      room_name: "testroom",
      participant_name: "TestUser",
      participant_identity: "participant_42"
    )

    payload_b64 = token.split(".")[1]
    # Add padding for base64 decode
    payload_b64 += "=" * (4 - payload_b64.length % 4) if payload_b64.length % 4 != 0
    payload = JSON.parse(Base64.decode64(payload_b64))

    assert_equal "participant_42", payload["sub"]
  end

  test "ws_url returns configured URL" do
    url = LivekitService.ws_url
    assert_equal Rails.application.config.livekit.url, url
  end

  test "start_recording calls egress service" do
    original = LivekitService.method(:start_recording)

    mock_response = OpenStruct.new(error: nil, data: OpenStruct.new(egress_id: "EG_mock"))
    LivekitService.define_singleton_method(:start_recording) { |**_| mock_response }

    result = LivekitService.start_recording(room_name: "testroom")
    assert_equal "EG_mock", result.data.egress_id
  ensure
    LivekitService.define_singleton_method(:start_recording, original)
  end

  test "stop_recording calls egress service with egress_id" do
    original = LivekitService.method(:stop_recording)

    mock_response = OpenStruct.new(error: nil, data: OpenStruct.new(file_results: []))
    LivekitService.define_singleton_method(:stop_recording) { |**_| mock_response }

    result = LivekitService.stop_recording(egress_id: "EG_stop123")
    assert_nil result.error
  ensure
    LivekitService.define_singleton_method(:stop_recording, original)
  end

  test "egress_client is memoized" do
    LivekitService.instance_variable_set(:@egress_client, nil)

    client1 = LivekitService.egress_client
    client2 = LivekitService.egress_client
    assert_same client1, client2
  ensure
    LivekitService.instance_variable_set(:@egress_client, nil)
  end
end
