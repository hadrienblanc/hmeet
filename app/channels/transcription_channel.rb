class TranscriptionChannel < ApplicationCable::Channel
  def subscribed
    @room = Room.find_by(code: params[:room_code])
    return reject unless @room

    stream_from "transcription_#{@room.code}"
  end

  def unsubscribed
  end

  def send_segment(data)
    return unless @room

    recording = @room.current_recording
    return unless recording

    participant = @room.participants.find_by(id: data["participant_id"])
    return unless participant

    segment = recording.transcript_segments.create!(
      participant: participant,
      text: data["text"],
      started_at: data["started_at"],
      source: :live
    )

    ActionCable.server.broadcast(
      "transcription_#{@room.code}",
      {
        type: "segment",
        speaker: participant.display_name,
        text: segment.text,
        timestamp: segment.timestamp_formatted
      }
    )
  end
end
