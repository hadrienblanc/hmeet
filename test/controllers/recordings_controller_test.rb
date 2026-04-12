require "test_helper"

class RecordingsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  fixtures :users, :rooms, :participants

  setup do
    @user = users(:one)
    @room = rooms(:one)
    @recording = @room.recordings.create!(
      status: :completed,
      egress_id: "EG_test",
      started_at: 1.hour.ago,
      ended_at: 30.minutes.ago,
      duration: 1800,
      transcript: "Test transcript"
    )
  end

  test "index rejects unauthenticated non-participant" do
    get room_recordings_path(@room)
    assert_redirected_to root_path
  end

  test "index requires participant access" do
    other_user = users(:two)
    sign_in other_user

    get room_recordings_path(@room)
    assert_redirected_to root_path
  end

  test "guest participant can access recordings via session token" do
    # Full flow: guest joins, host accepts, then guest accesses recordings
    get join_room_path(code: @room.code)
    get waiting_room_path(@room), params: { guest_name: "Alice" }

    # Promote the guest in-place so the session-stored token still matches.
    guest = Participant.last
    guest.update!(status: :accepted)

    get room_recordings_path(@room)
    assert_response :success
  end

  test "guest in pending state cannot access recordings" do
    get join_room_path(code: @room.code)
    get waiting_room_path(@room), params: { guest_name: "Alice" }
    # Status stays pending — host hasn't accepted yet

    get room_recordings_path(@room)
    assert_redirected_to root_path
  end

  test "guest without valid session cannot access recordings" do
    @room.participants.create!(guest_name: "Alice", status: :accepted)

    # No session setup — direct access
    get room_recordings_path(@room)
    assert_redirected_to root_path
  end

  test "index shows recordings for participant" do
    sign_in @user

    get room_recordings_path(@room)
    assert_response :success
    assert_select "body"
  end

  test "show displays recording details" do
    sign_in @user

    get room_recording_path(@room, @recording)
    assert_response :success
  end

  test "show displays transcript" do
    sign_in @user

    get room_recording_path(@room, @recording)
    assert_response :success
    assert_match "Test transcript", response.body
  end

  test "show displays live segments" do
    sign_in @user
    participant = participants(:host_one)

    @recording.transcript_segments.create!(
      participant: participant,
      text: "Hello from live",
      started_at: 10.0,
      source: :live
    )

    get room_recording_path(@room, @recording)
    assert_response :success
    assert_match "Hello from live", response.body
  end

  test "download rejects unauthenticated non-participant" do
    get download_room_recording_path(@room, @recording)
    assert_redirected_to root_path
  end

  test "download requires participant access" do
    other_user = users(:two)
    sign_in other_user

    get download_room_recording_path(@room, @recording)
    assert_redirected_to root_path
  end

  test "download redirects when file not found" do
    sign_in @user

    get download_room_recording_path(@room, @recording)
    assert_redirected_to room_recording_path(@room, @recording)
  end

  test "download sends file when exists" do
    sign_in @user

    # Create test file
    FileUtils.mkdir_p(Rails.root.join("storage/recordings"))
    test_file = Rails.root.join("storage/recordings/test_download.ogg")
    File.write(test_file, "test audio content")
    @recording.update!(file_path: "test_download.ogg")

    get download_room_recording_path(@room, @recording)
    assert_response :success
    assert_equal "audio/ogg", response.content_type

    # Cleanup
    File.delete(test_file) if File.exist?(test_file)
  end

  test "retry_transcription requires host" do
    other_user = users(:two)
    @room.participants.create!(user: other_user, status: :accepted)
    sign_in other_user

    post retry_transcription_room_recording_path(@room, @recording)
    assert_redirected_to room_recording_path(@room, @recording)
    assert_equal "Action réservée à l'hôte", flash[:alert]
  end

  test "retry_transcription resets and re-enqueues job" do
    sign_in @user

    FileUtils.mkdir_p(Rails.root.join("storage/recordings"))
    test_file = Rails.root.join("storage/recordings/test_retry.ogg")
    File.write(test_file, "test audio content")
    @recording.update!(file_path: "test_retry.ogg", status: :failed, transcript: "old", summary: "old summary")

    assert_enqueued_with(job: TranscribeRecordingJob) do
      post retry_transcription_room_recording_path(@room, @recording)
    end

    assert_redirected_to room_recording_path(@room, @recording)
    @recording.reload
    assert @recording.processing?
    assert_nil @recording.transcript
    assert_nil @recording.summary
  ensure
    File.delete(test_file) if test_file && File.exist?(test_file)
  end

  test "retry_transcription redirects when file not found" do
    sign_in @user
    @recording.update!(file_path: nil)

    post retry_transcription_room_recording_path(@room, @recording)
    assert_redirected_to room_recording_path(@room, @recording)
  end

  test "rejected participant cannot access recordings" do
    other_user = users(:two)
    @room.participants.create!(user: other_user, status: :rejected)
    sign_in other_user

    get room_recordings_path(@room)
    assert_redirected_to root_path
  end

  test "stream returns 404 when file not found" do
    sign_in @user
    @recording.update!(file_path: nil)

    get stream_room_recording_path(@room, @recording)
    assert_response :not_found
  end

  test "stream sends file with correct headers" do
    sign_in @user

    FileUtils.mkdir_p(Rails.root.join("storage/recordings"))
    test_file = Rails.root.join("storage/recordings/stream_test.ogg")
    File.write(test_file, "x" * 1000)
    @recording.update!(file_path: "stream_test.ogg")

    get stream_room_recording_path(@room, @recording)
    assert_response :success
    assert_equal "bytes", response.headers["Accept-Ranges"]
  ensure
    File.delete(test_file) if test_file && File.exist?(test_file)
  end

  test "stream handles Range header with 206" do
    sign_in @user

    FileUtils.mkdir_p(Rails.root.join("storage/recordings"))
    test_file = Rails.root.join("storage/recordings/range_test.ogg")
    File.write(test_file, "x" * 1000)
    @recording.update!(file_path: "range_test.ogg")

    get stream_room_recording_path(@room, @recording), headers: { "Range" => "bytes=0-499" }
    assert_response 206
    assert_equal "bytes 0-499/1000", response.headers["Content-Range"]
    assert_equal "500", response.headers["Content-Length"]
  ensure
    File.delete(test_file) if test_file && File.exist?(test_file)
  end

  test "all action lists all recordings" do
    sign_in @user

    get all_room_recordings_path(@room)
    assert_response :success
  end
end
