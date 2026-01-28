require "test_helper"

class RecordingTest < ActiveSupport::TestCase
  fixtures :users, :rooms

  setup do
    @room = rooms(:one)
  end

  test "status enum" do
    recording = Recording.new(room: @room, status: :recording, started_at: Time.current)
    assert recording.recording?

    recording.status = :processing
    assert recording.processing?

    recording.status = :completed
    assert recording.completed?
  end

  test "duration_formatted returns nil without duration" do
    recording = Recording.new(room: @room)
    assert_nil recording.duration_formatted
  end

  test "duration_formatted formats minutes and seconds" do
    recording = Recording.new(room: @room, duration: 125)
    assert_equal "2:05", recording.duration_formatted
  end

  test "file_exists? returns false without file_path" do
    recording = Recording.new(room: @room)
    assert_not recording.file_exists?
  end
end
