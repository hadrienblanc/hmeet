require "test_helper"

class TranscribeRecordingJobTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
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

  test "skips when file does not exist" do
    recording = @room.recordings.create!(
      status: :processing,
      egress_id: "EG_nofile",
      started_at: 1.minute.ago,
      ended_at: Time.current,
      file_path: "nonexistent.ogg"
    )

    TranscribeRecordingJob.perform_now(recording.id)

    recording.reload
    assert recording.processing?
  end

  test "enqueues GenerateSummaryJob after success" do
    recording = @room.recordings.create!(
      status: :processing,
      egress_id: "EG_chain",
      started_at: 1.minute.ago,
      ended_at: Time.current,
      file_path: "chain_test.ogg"
    )

    temp_file = Rails.root.join("storage/recordings/chain_test.ogg")
    FileUtils.mkdir_p(temp_file.dirname)
    File.write(temp_file, "fake audio")

    TranscriptionService.define_singleton_method(:transcribe) { |_| "Transcribed" }

    assert_enqueued_with(job: GenerateSummaryJob) do
      TranscribeRecordingJob.perform_now(recording.id)
    end
  ensure
    File.delete(temp_file) if temp_file && File.exist?(temp_file)
  end

  test "re-raises unexpected errors after marking failed" do
    recording = @room.recordings.create!(
      status: :processing,
      egress_id: "EG_unexpected",
      started_at: 1.minute.ago,
      ended_at: Time.current,
      file_path: "unexpected_test.ogg"
    )

    temp_file = Rails.root.join("storage/recordings/unexpected_test.ogg")
    FileUtils.mkdir_p(temp_file.dirname)
    File.write(temp_file, "fake audio")

    TranscriptionService.define_singleton_method(:transcribe) { |_| raise RuntimeError, "Unexpected" }

    assert_raises(RuntimeError) do
      TranscribeRecordingJob.perform_now(recording.id)
    end

    recording.reload
    assert recording.failed?
  ensure
    File.delete(temp_file) if temp_file && File.exist?(temp_file)
  end
end
