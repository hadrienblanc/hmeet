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

  test "index requires authentication" do
    get room_recordings_path(@room)
    assert_redirected_to new_user_session_path
  end

  test "index requires participant access" do
    other_user = users(:two)
    sign_in other_user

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
end
