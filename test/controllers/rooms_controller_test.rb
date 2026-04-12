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

  test "lobby rejects direct access without going through /join" do
    # Unauthenticated user who guessed the room ID must be rejected
    get lobby_room_path(@room)
    assert_redirected_to root_path
  end

  test "lobby accessible after arriving via /join with valid code" do
    get join_room_path(code: @room.code)
    follow_redirect!
    assert_response :success
  end

  test "lobby accessible for room host" do
    sign_in @user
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

    stub = ->(**_) { OpenStruct.new(error: nil, data: OpenStruct.new(egress_id: "EG_test")) }
    stub_class_method(LivekitService, :start_recording, stub) do
      post start_recording_room_path(@room)
      assert_response :success
      assert @room.reload.recording?
    end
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

    stub = ->(**_) { OpenStruct.new(error: nil, data: OpenStruct.new(file_results: [])) }
    stub_class_method(LivekitService, :stop_recording, stub) do
      post stop_recording_room_path(@room)
      assert_response :success
      assert_not @room.reload.recording?
    end
  end

  test "stop_recording forbidden for non-host" do
    other_user = users(:two)
    @room.participants.create!(user: other_user, status: :accepted)
    sign_in other_user

    post stop_recording_room_path(@room)
    assert_response :forbidden
  end

  test "stop_recording returns not_found without active recording" do
    sign_in @user
    post stop_recording_room_path(@room)
    assert_response :not_found
  end

  test "start_recording returns conflict when already recording" do
    sign_in @user
    @room.recordings.create!(status: :recording, egress_id: "EG_existing", started_at: Time.current)

    post start_recording_room_path(@room)
    assert_response :conflict
  end

  test "start_recording returns service_unavailable on LiveKit error" do
    sign_in @user

    stub = ->(**_) { raise StandardError, "LiveKit down" }
    stub_class_method(LivekitService, :start_recording, stub) do
      post start_recording_room_path(@room)
      assert_response :service_unavailable
    end
  end

  test "end_room as host ends the room" do
    sign_in @user
    @room.update!(started_at: Time.current)

    post end_room_room_path(@room)
    assert_response :success
    assert @room.reload.ended?
  end

  test "end_room forbidden for non-host" do
    other_user = users(:two)
    @room.participants.create!(user: other_user, status: :accepted)
    sign_in other_user

    post end_room_room_path(@room)
    assert_response :forbidden
  end

  test "end_room returns ok when already ended" do
    sign_in @user
    @room.update!(ended_at: Time.current)

    post end_room_room_path(@room)
    assert_response :success
  end

  test "end_room stops active recording" do
    sign_in @user
    @room.recordings.create!(status: :recording, egress_id: "EG_end", started_at: 1.minute.ago)

    stub = ->(**_) { OpenStruct.new(error: nil, data: OpenStruct.new(file_results: [])) }
    stub_class_method(LivekitService, :stop_recording, stub) do
      post end_room_room_path(@room)
      assert_response :success
      assert @room.reload.ended?
      assert_not @room.recording?
    end
  end

  test "reject_participant as host rejects participant" do
    sign_in @user
    guest = @room.participants.create!(guest_name: "Guest", status: :pending)

    post reject_participant_room_path(@room), params: { participant_id: guest.id }
    assert_response :success

    guest.reload
    assert guest.rejected?
  end

  test "reject_participant forbidden for non-host" do
    other_user = users(:two)
    @room.participants.create!(user: other_user, status: :accepted)
    sign_in other_user

    guest = @room.participants.create!(guest_name: "Guest", status: :pending)

    post reject_participant_room_path(@room), params: { participant_id: guest.id }
    assert_response :forbidden
    guest.reload
    assert guest.pending?
  end

  test "lobby for ended room redirects" do
    @room.update!(ended_at: Time.current)
    get lobby_room_path(@room)
    assert_redirected_to root_path
  end

  test "show for ended room redirects" do
    sign_in @user
    @room.update!(ended_at: Time.current)

    get room_path(@room)
    assert_redirected_to root_path
  end

  test "show sets started_at when host first joins" do
    sign_in @user
    assert_nil @room.started_at

    get room_path(@room)
    assert_response :success
    assert_not_nil @room.reload.started_at
  end

  test "waiting with guest_name creates pending participant" do
    get join_room_path(code: @room.code) # Set session code flag
    assert_difference "Participant.count", 1 do
      get waiting_room_path(@room), params: { guest_name: "Bob" }
    end
    assert_response :success
  end

  test "waiting stores session_token for guest" do
    get join_room_path(code: @room.code)
    get waiting_room_path(@room), params: { guest_name: "Alice" }
    participant = Participant.last

    # Both participant_id AND session_token should be in session
    assert_equal participant.id, session["participant_#{@room.id}"]
    assert_equal participant.session_token, session["participant_token_#{@room.id}"]
    assert_not_nil participant.session_token
  end

  test "waiting rejects direct access without going through /join" do
    assert_no_difference "Participant.count" do
      get waiting_room_path(@room), params: { guest_name: "Attacker" }
    end
    assert_redirected_to root_path
  end

  test "waiting rejects guest_name over 50 chars" do
    get join_room_path(code: @room.code)
    assert_no_difference "Participant.count" do
      get waiting_room_path(@room), params: { guest_name: "a" * 51 }
    end
    assert_redirected_to lobby_room_path(@room)
  end

  test "waiting rejects when pending limit reached" do
    get join_room_path(code: @room.code)
    # Fill up to limit
    50.times { |i| @room.participants.create!(guest_name: "Guest#{i}", status: :pending) }

    assert_no_difference "Participant.count" do
      get waiting_room_path(@room), params: { guest_name: "OneMore" }
    end
    assert_redirected_to lobby_room_path(@room)
  end

  test "waiting without guest_name redirects to lobby" do
    get join_room_path(code: @room.code)
    get waiting_room_path(@room), params: { guest_name: "" }
    assert_redirected_to lobby_room_path(@room)
  end

  test "waiting for signed-in user creates participant" do
    sign_in users(:two)
    get join_room_path(code: @room.code)

    assert_difference "Participant.count", 1 do
      get waiting_room_path(@room)
    end
  end

  test "waiting redirects accepted participant to room" do
    sign_in @user
    # user one is already accepted host

    get waiting_room_path(@room)
    assert_redirected_to room_path(@room)
  end

  test "join is case insensitive" do
    get join_room_path(code: @room.code.upcase)
    assert_redirected_to lobby_room_path(@room)
  end

  test "stop_recording returns service_unavailable on error" do
    sign_in @user
    @room.recordings.create!(status: :recording, egress_id: "EG_err", started_at: 1.minute.ago)

    stub = ->(**_) { raise StandardError, "fail" }
    stub_class_method(LivekitService, :stop_recording, stub) do
      post stop_recording_room_path(@room)
      assert_response :service_unavailable
    end
  end

  test "end_room broadcasts refresh to lifecycle stream" do
    sign_in @user
    @room.update!(started_at: Time.current)

    received_stream = nil
    stub = ->(stream) { received_stream = stream }
    stub_class_method(Turbo::StreamsChannel, :broadcast_refresh_to, stub) do
      post end_room_room_path(@room)
    end

    assert_equal "room_#{@room.id}_lifecycle", received_stream
  end

  test "end_room still marks room ended when stop_recording raises" do
    sign_in @user
    @room.recordings.create!(status: :recording, egress_id: "EG_end_err", started_at: 1.minute.ago)

    stub = ->(**_) { raise StandardError, "LiveKit down" }
    stub_class_method(LivekitService, :stop_recording, stub) do
      post end_room_room_path(@room)
      # Primary action succeeds even when recording stop fails
      assert_response :success
    end

    assert @room.reload.ended?, "Room should be marked ended even if recording stop failed"
  end

  test "show for guest with session participant" do
    # Create an accepted guest participant
    guest = @room.participants.create!(guest_name: "SessionGuest", status: :accepted)

    # Simulate session by going through waiting first
    get waiting_room_path(@room), params: { guest_name: "SessionGuest" }

    # The session now has the participant id, show should work
    get room_path(@room)
    # Guest without accepted participant should redirect to waiting
    # (session participant is a new pending one, not the accepted one)
    assert_response :redirect
  end
end
