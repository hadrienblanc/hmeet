require "test_helper"

class RoomTest < ActiveSupport::TestCase
  fixtures :users, :rooms, :participants

  setup do
    @room = rooms(:one)
  end

  test "generates code on create" do
    room = Room.new(user: users(:one))
    room.save!
    assert_match(/\A[a-z0-9]{8}\z/, room.code)
  end

  test "recording? returns false without active recording" do
    assert_not @room.recording?
  end

  test "recording? returns true with active recording" do
    @room.recordings.create!(status: :recording, egress_id: "EG_test", started_at: Time.current)
    assert @room.recording?
  end

  test "current_recording returns active recording" do
    recording = @room.recordings.create!(status: :recording, egress_id: "EG_test", started_at: Time.current)
    assert_equal recording, @room.current_recording
  end

  test "start_recording! creates recording with mocked LiveKit" do
    mock_data = OpenStruct.new(egress_id: "EG_new123")
    mock_response = OpenStruct.new(error: nil, data: mock_data)

    LivekitService.define_singleton_method(:start_recording) { |**_| mock_response }
    recording = @room.start_recording!
    assert recording.persisted?
    assert_equal "EG_new123", recording.egress_id
    assert recording.recording?
  end

  test "start_recording! returns existing if already recording" do
    existing = @room.recordings.create!(status: :recording, egress_id: "EG_existing", started_at: Time.current)

    result = @room.start_recording!
    assert_equal existing, result
  end

  test "stop_recording! updates recording with mocked LiveKit" do
    recording = @room.recordings.create!(status: :recording, egress_id: "EG_test", started_at: 1.minute.ago)

    mock_data = OpenStruct.new(file_results: [])
    mock_response = OpenStruct.new(error: nil, data: mock_data)

    LivekitService.define_singleton_method(:stop_recording) { |**_| mock_response }
    result = @room.stop_recording!
    assert result.processing?
    assert_not_nil result.ended_at
    assert_not_nil result.duration
  end

  test "host? returns true for host participant" do
    assert @room.host?(users(:one))
  end

  test "host? returns false for non-host" do
    assert_not @room.host?(users(:two))
  end
end
