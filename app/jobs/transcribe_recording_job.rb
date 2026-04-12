class TranscribeRecordingJob < ApplicationJob
  queue_as :default

  def perform(recording_id)
    recording = Recording.find(recording_id)
    return unless recording.processing?
    return unless recording.file_exists?

    transcript = TranscriptionService.transcribe(recording.full_path)

    recording.update!(
      transcript: transcript,
      status: :completed
    )

    broadcast_recording_update(recording)
    GenerateSummaryJob.perform_later(recording.id)
  rescue TranscriptionService::TranscriptionError => error
    Rails.logger.error("Transcription failed for recording #{recording_id}: #{error.message}")
    recording.update!(status: :failed)
    broadcast_recording_update(recording)
  rescue => error
    Rails.logger.error("Unexpected error transcribing recording #{recording_id}: #{error.message}")
    recording.update!(status: :failed)
    broadcast_recording_update(recording)
    raise
  end

  private

  def broadcast_recording_update(recording)
    Turbo::StreamsChannel.broadcast_replace_to(
      "recording_#{recording.id}",
      target: "recording_transcript",
      partial: "recordings/transcript",
      locals: { recording: recording }
    )
  end
end
