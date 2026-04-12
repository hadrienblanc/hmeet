class GenerateSummaryJob < ApplicationJob
  queue_as :default

  def perform(recording_id)
    recording = Recording.find(recording_id)

    transcript = build_transcript(recording)
    return if transcript.blank?

    result = SummaryService.generate(transcript)

    todos_text = result[:todos]&.join("\n").presence

    recording.update!(
      summary: result[:summary],
      todos: todos_text
    )

    broadcast_recording_update(recording)
  rescue SummaryService::SummaryError => error
    Rails.logger.error("Summary generation failed for recording #{recording_id}: #{error.message}")
  end

  private

  def build_transcript(recording)
    return recording.transcript if recording.transcript.present?

    segments = recording.transcript_segments.live.chronological.includes(:participant)
    return nil if segments.empty?

    segments.map { |segment| "#{segment.speaker_name}: #{segment.text}" }.join("\n")
  end

  def broadcast_recording_update(recording)
    Turbo::StreamsChannel.broadcast_replace_to(
      "recording_#{recording.id}",
      target: "recording_summary",
      partial: "recordings/summary",
      locals: { recording: recording }
    )

    Turbo::StreamsChannel.broadcast_replace_to(
      "recording_#{recording.id}",
      target: "recording_todos",
      partial: "recordings/todos",
      locals: { recording: recording }
    )
  end
end
