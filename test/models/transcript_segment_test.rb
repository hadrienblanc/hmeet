require "test_helper"

class TranscriptSegmentTest < ActiveSupport::TestCase
  fixtures :users, :rooms, :participants

  setup do
    @room = rooms(:one)
    @participant = participants(:host_one)
    @recording = @room.recordings.create!(
      status: :recording,
      egress_id: "EG_test",
      started_at: Time.current
    )
  end

  test "belongs to recording and participant" do
    segment = TranscriptSegment.new(
      recording: @recording,
      participant: @participant,
      text: "Hello world",
      started_at: 10.5,
      source: :live
    )
    assert segment.valid?
  end

  test "source enum" do
    segment = TranscriptSegment.new(
      recording: @recording,
      participant: @participant,
      text: "Test",
      source: :live
    )
    assert segment.live?

    segment.source = :whisper
    assert segment.whisper?
  end

  test "timestamp_formatted" do
    segment = TranscriptSegment.new(started_at: 125.5)
    assert_equal "02:05", segment.timestamp_formatted
  end

  test "timestamp_formatted returns 00:00 without started_at" do
    segment = TranscriptSegment.new
    assert_equal "00:00", segment.timestamp_formatted
  end

  test "speaker_name returns participant display_name" do
    segment = TranscriptSegment.new(participant: @participant)
    assert_equal @participant.display_name, segment.speaker_name
  end

  test "chronological scope orders by started_at" do
    @recording.transcript_segments.create!(participant: @participant, text: "Second", started_at: 20, source: :live)
    @recording.transcript_segments.create!(participant: @participant, text: "First", started_at: 10, source: :live)

    segments = @recording.transcript_segments.chronological
    assert_equal "First", segments.first.text
    assert_equal "Second", segments.last.text
  end
end
