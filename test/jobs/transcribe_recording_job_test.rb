require "test_helper"

class TranscribeRecordingJobTest < ActiveSupport::TestCase
  fixtures :users, :rooms

  setup do
    @room = rooms(:one)
    @original_transcribe = TranscriptionService.method(:transcribe)
  end

  teardown do
    TranscriptionService.define_singleton_method(:transcribe, @original_transcribe)
  end

  test "transcribes recording and updates status" do
    recording = @room.recordings.create!(
      status: :processing,
      egress_id: "EG_test",
      started_at: 1.minute.ago,
      ended_at: Time.current,
      file_path: "test.ogg"
    )

    # Create a temp file
    temp_file = Rails.root.join("storage/recordings/test.ogg")
    FileUtils.mkdir_p(temp_file.dirname)
    File.write(temp_file, "fake audio content")

    TranscriptionService.define_singleton_method(:transcribe) { |_| "Hello world transcription" }

    TranscribeRecordingJob.perform_now(recording.id)

    recording.reload
    assert recording.completed?
    assert_equal "Hello world transcription", recording.transcript
  ensure
    File.delete(temp_file) if temp_file && File.exist?(temp_file)
  end

  test "marks recording as failed on transcription error" do
    recording = @room.recordings.create!(
      status: :processing,
      egress_id: "EG_test",
      started_at: 1.minute.ago,
      ended_at: Time.current,
      file_path: "error_test.ogg"
    )

    temp_file = Rails.root.join("storage/recordings/error_test.ogg")
    FileUtils.mkdir_p(temp_file.dirname)
    File.write(temp_file, "fake audio content")

    TranscriptionService.define_singleton_method(:transcribe) do |_|
      raise TranscriptionService::TranscriptionError, "API error"
    end

    TranscribeRecordingJob.perform_now(recording.id)

    recording.reload
    assert recording.failed?
  ensure
    File.delete(temp_file) if temp_file && File.exist?(temp_file)
  end

  test "skips if recording not processing" do
    recording = @room.recordings.create!(
      status: :completed,
      egress_id: "EG_test",
      started_at: 1.minute.ago,
      ended_at: Time.current,
      transcript: "existing"
    )

    TranscribeRecordingJob.perform_now(recording.id)

    recording.reload
    assert_equal "existing", recording.transcript
  end
end
