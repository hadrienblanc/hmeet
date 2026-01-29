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
    GenerateSummaryJob.perform_later(recording.id)
  rescue TranscriptionService::TranscriptionError => e
    Rails.logger.error("Transcription failed for recording #{recording_id}: #{e.message}")
    recording.update!(status: :failed)
  rescue => e
    Rails.logger.error("Unexpected error transcribing recording #{recording_id}: #{e.message}")
    recording.update!(status: :failed)
    raise
  end
end
