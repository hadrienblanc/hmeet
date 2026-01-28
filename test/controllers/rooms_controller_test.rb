require "test_helper"

class RoomsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  fixtures :users, :rooms, :participants

  setup do
    @user = users(:one)
    @room = rooms(:one)
  end

  test "create requires authentication" do
    post rooms_path
    assert_redirected_to new_user_session_path
  end

  test "create creates room and redirects" do
    sign_in @user

    assert_difference "Room.count", 1 do
      post rooms_path
    end

    room = Room.last
    assert_redirected_to room_path(room)
    assert room.host?(@user)
  end

  test "lobby is accessible without auth" do
    get lobby_room_path(@room)
    assert_response :success
  end

  test "join redirects to lobby with valid code" do
    get join_room_path(code: @room.code)
    assert_redirected_to lobby_room_path(@room)
  end

  test "join redirects to root with invalid code" do
    get join_room_path(code: "invalid")
    assert_redirected_to root_path
  end

  test "show requires accepted participant" do
    sign_in @user
    # User is host and accepted
    get room_path(@room)
    assert_response :success
  end

  test "show redirects non-participant to waiting" do
    other_user = users(:two)
    sign_in other_user

    get room_path(@room)
    assert_redirected_to waiting_room_path(@room)
  end

  test "accept_participant requires host" do
    sign_in @user
    guest = @room.participants.create!(guest_name: "Guest", status: :pending)

    post accept_participant_room_path(@room), params: { participant_id: guest.id }
    assert_response :success

    guest.reload
    assert guest.accepted?
  end

  test "accept_participant forbidden for non-host" do
    other_user = users(:two)
    @room.participants.create!(user: other_user, status: :accepted)
    sign_in other_user

    guest = @room.participants.create!(guest_name: "Guest", status: :pending)

    post accept_participant_room_path(@room), params: { participant_id: guest.id }
    # Non-host can't accept
    guest.reload
    assert guest.pending?
  end

  test "start_recording requires host" do
    sign_in @user

    LivekitService.define_singleton_method(:start_recording) do |**_|
      OpenStruct.new(error: nil, data: OpenStruct.new(egress_id: "EG_test"))
    end

    post start_recording_room_path(@room)
    assert_response :success
    assert @room.reload.recording?
  end

  test "start_recording forbidden for non-host" do
    other_user = users(:two)
    @room.participants.create!(user: other_user, status: :accepted)
    sign_in other_user

    post start_recording_room_path(@room)
    assert_response :forbidden
  end

  test "stop_recording stops active recording" do
    sign_in @user
    @room.recordings.create!(status: :recording, egress_id: "EG_test", started_at: 1.minute.ago)

    LivekitService.define_singleton_method(:stop_recording) do |**_|
      OpenStruct.new(error: nil, data: OpenStruct.new(file_results: []))
    end

    post stop_recording_room_path(@room)
    assert_response :success
    assert_not @room.reload.recording?
  end
end
