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

  test "file_exists? returns true when file exists" do
    dir = Rails.root.join("storage/recordings")
    FileUtils.mkdir_p(dir)
    test_file = dir.join("exists_test.ogg")
    File.write(test_file, "content")

    recording = Recording.new(room: @room, file_path: "exists_test.ogg")
    assert recording.file_exists?
  ensure
    File.delete(test_file) if test_file && File.exist?(test_file)
  end

  test "file_exists? returns false when file_path set but file missing" do
    recording = Recording.new(room: @room, file_path: "nonexistent.ogg")
    assert_not recording.file_exists?
  end

  test "file_exists? rejects path traversal attempt" do
    recording = Recording.new(room: @room, file_path: "../../etc/passwd")
    assert_not recording.file_exists?
    assert_nil recording.full_path
  end

  test "full_path rejects non-ogg extension" do
    recording = Recording.new(room: @room, file_path: "evil.sh")
    assert_nil recording.full_path
  end

  test "full_path rejects unsafe characters" do
    recording = Recording.new(room: @room, file_path: "foo;bar.ogg")
    assert_nil recording.full_path
  end

  test "safe_filename? accepts valid LiveKit-style filename" do
    recording = Recording.new(room: @room, file_path: "testroom_1234567890.ogg")
    assert recording.safe_filename?
  end

  test "model validation rejects unsafe file_path on save" do
    recording = @room.recordings.build(
      status: :processing, egress_id: "EG_bad",
      started_at: Time.current, file_path: "../../etc/passwd"
    )
    assert_not recording.valid?
    assert_includes recording.errors[:file_path], "is invalid"
  end

  test "model validation allows nil file_path" do
    recording = @room.recordings.build(
      status: :recording, egress_id: "EG_new",
      started_at: Time.current
    )
    assert recording.valid?
  end

  test "failed status" do
    recording = Recording.new(room: @room, status: :failed, started_at: Time.current)
    assert recording.failed?
  end

  test "full_path joins storage/recordings with filename" do
    recording = Recording.new(room: @room, file_path: "/some/path/audio.ogg")
    assert_equal Rails.root.join("storage/recordings", "audio.ogg").to_s, recording.full_path.to_s
  end

  test "full_path returns nil without file_path" do
    recording = Recording.new(room: @room, file_path: nil)
    assert_nil recording.full_path
  end

  test "filename extracts basename" do
    recording = Recording.new(file_path: "/recordings/room_123.ogg")
    assert_equal "room_123.ogg", recording.filename
  end

  test "filename returns nil for blank file_path" do
    recording = Recording.new(file_path: nil)
    assert_nil recording.filename
  end

  test "recent scope orders by created_at desc" do
    old = @room.recordings.create!(status: :completed, started_at: 2.hours.ago, egress_id: "EG_old")
    new_rec = @room.recordings.create!(status: :completed, started_at: 1.hour.ago, egress_id: "EG_new")

    recent = @room.recordings.recent
    assert_equal new_rec, recent.first
    assert_equal old, recent.last
  end
end
