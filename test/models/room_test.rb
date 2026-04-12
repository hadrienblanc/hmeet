require "test_helper"

class RoomTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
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

    stub_class_method(LivekitService, :start_recording, ->(**_) { mock_response }) do
      recording = @room.start_recording!
      assert recording.persisted?
      assert_equal "EG_new123", recording.egress_id
      assert recording.recording?
    end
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

    stub_class_method(LivekitService, :stop_recording, ->(**_) { mock_response }) do
      result = @room.stop_recording!
      assert result.processing?
      assert_not_nil result.ended_at
      assert_not_nil result.duration
    end
  end

  test "host? returns true for host participant" do
    assert @room.host?(users(:one))
  end

  test "host? returns false for non-host" do
    assert_not @room.host?(users(:two))
  end

  test "host? returns false for nil user without querying DB" do
    assert_no_queries do
      assert_not @room.host?(nil)
    end
  end

  test "active? is true when started and not ended" do
    @room.update!(started_at: Time.current, ended_at: nil)
    assert @room.active?
  end

  test "active? is false when not started" do
    @room.update!(started_at: nil, ended_at: nil)
    assert_not @room.active?
  end

  test "active? is false when ended" do
    @room.update!(started_at: 1.hour.ago, ended_at: Time.current)
    assert_not @room.active?
  end

  test "ended? returns true when ended_at present" do
    @room.update!(ended_at: Time.current)
    assert @room.ended?
  end

  test "ended? returns false when ended_at nil" do
    @room.update!(ended_at: nil)
    assert_not @room.ended?
  end

  test "host returns first host participant" do
    host = @room.host
    assert host.host?
    assert_equal users(:one), host.user
  end

  test "pending_participants returns only pending" do
    @room.participants.create!(guest_name: "Pending Guy", status: :pending)
    assert_equal 1, @room.pending_participants.count
    assert @room.pending_participants.first.pending?
  end

  test "accepted_participants returns only accepted" do
    count = @room.accepted_participants.count
    assert count > 0
    @room.accepted_participants.each { |p| assert p.accepted? }
  end

  test "code must be unique" do
    room2 = Room.new(user: users(:two), code: @room.code)
    assert_not room2.valid?
    assert_includes room2.errors[:code], "has already been taken"
  end

  test "does not overwrite manually set code" do
    room = Room.new(user: users(:one), code: "mycode12")
    room.save!
    assert_equal "mycode12", room.code
  end

  test "start_recording! raises on LiveKit error" do
    mock_response = OpenStruct.new(error: "LiveKit down", data: nil)
    stub_class_method(LivekitService, :start_recording, ->(**_) { mock_response }) do
      assert_raises(RuntimeError) { @room.start_recording! }
    end
  end

  test "stop_recording! raises on LiveKit error" do
    @room.recordings.create!(status: :recording, egress_id: "EG_err", started_at: 1.minute.ago)

    mock_response = OpenStruct.new(error: "Stop failed", data: nil)
    stub_class_method(LivekitService, :stop_recording, ->(**_) { mock_response }) do
      assert_raises(RuntimeError) { @room.stop_recording! }
    end
  end

  test "stop_recording! strips path components from LiveKit filename" do
    @room.recordings.create!(status: :recording, egress_id: "EG_path", started_at: 1.minute.ago)

    # LiveKit returns a full path — must be reduced to basename to pass validation
    mock_data = OpenStruct.new(file_results: [ OpenStruct.new(filename: "/recordings/subdir/foo.ogg") ])
    mock_response = OpenStruct.new(error: nil, data: mock_data)

    stub_class_method(LivekitService, :stop_recording, ->(**_) { mock_response }) do
      result = @room.stop_recording!
      assert_equal "foo.ogg", result.file_path
    end
  end

  test "stop_recording! enqueues TranscribeRecordingJob" do
    @room.recordings.create!(status: :recording, egress_id: "EG_job", started_at: 1.minute.ago)

    mock_data = OpenStruct.new(file_results: [])
    mock_response = OpenStruct.new(error: nil, data: mock_data)
    stub_class_method(LivekitService, :stop_recording, ->(**_) { mock_response }) do
      assert_enqueued_with(job: TranscribeRecordingJob) do
        @room.stop_recording!
      end
    end
  end

  test "stop_recording! returns nil when no active recording" do
    assert_nil @room.stop_recording!
  end
end
