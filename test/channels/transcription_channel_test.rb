require "test_helper"

class TranscriptionChannelTest < ActionCable::Channel::TestCase
  fixtures :users, :rooms, :participants

  setup do
    @room = rooms(:one)
    @participant = participants(:host_one)
    @recording = @room.recordings.create!(
      status: :recording,
      egress_id: "EG_test",
      started_at: Time.current
    )
    stub_connection(current_participant_ids: [@participant.id, participants(:guest_one).id])
  end

  test "subscribes to room transcription stream" do
    subscribe(room_code: @room.code)

    assert subscription.confirmed?
    assert_has_stream "transcription_#{@room.code}"
  end

  test "rejects subscription with invalid room code" do
    subscribe(room_code: "invalid")

    assert subscription.rejected?
  end

  test "rejects subscription without room code" do
    subscribe(room_code: nil)

    assert subscription.rejected?
  end

  test "send_segment creates transcript segment and broadcasts when final" do
    subscribe(room_code: @room.code)

    assert_difference "TranscriptSegment.count", 1 do
      perform :send_segment, {
        participant_id: @participant.id,
        text: "Hello world",
        started_at: 10.5,
        is_final: true
      }
    end

    segment = TranscriptSegment.last
    assert_equal @recording, segment.recording
    assert_equal @participant, segment.participant
    assert_equal "Hello world", segment.text
    assert_equal 10.5, segment.started_at
    assert segment.live?
  end

  test "send_segment broadcasts but does not save when not final" do
    subscribe(room_code: @room.code)

    assert_no_difference "TranscriptSegment.count" do
      perform :send_segment, {
        participant_id: @participant.id,
        text: "Hello wor",
        started_at: 10.5,
        is_final: false
      }
    end
  end

  test "send_segment does nothing without active recording" do
    @recording.update!(status: :completed)
    subscribe(room_code: @room.code)

    assert_no_difference "TranscriptSegment.count" do
      perform :send_segment, {
        participant_id: @participant.id,
        text: "Hello world",
        started_at: 10.5,
        is_final: true
      }
    end
  end

  test "send_segment does nothing with invalid participant" do
    subscribe(room_code: @room.code)

    assert_no_difference "TranscriptSegment.count" do
      perform :send_segment, {
        participant_id: 99999,
        text: "Hello world",
        started_at: 10.5,
        is_final: true
      }
    end
  end

  test "send_segment rejects unauthorized participant_id" do
    stub_connection(current_participant_ids: [99999])
    subscribe(room_code: @room.code)

    assert_no_difference "TranscriptSegment.count" do
      perform :send_segment, {
        participant_id: @participant.id,
        text: "Spoofed",
        started_at: 5.0,
        is_final: true
      }
    end
  end

  test "send_segment rejects rejected participant" do
    rejected = @room.participants.create!(guest_name: "Rejected", status: :rejected)
    stub_connection(current_participant_ids: [rejected.id])
    subscribe(room_code: @room.code)

    assert_no_difference "TranscriptSegment.count" do
      perform :send_segment, {
        participant_id: rejected.id,
        text: "Should not work",
        started_at: 1.0,
        is_final: true
      }
    end
  end
end
