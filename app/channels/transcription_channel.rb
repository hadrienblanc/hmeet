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

    participant = find_authorized_participant(data["participant_id"])
    return unless participant

    ActionCable.server.broadcast(
      "transcription_#{@room.code}",
      {
        type: "segment",
        speaker: participant.display_name,
        text: data["text"],
        is_final: data["is_final"]
      }
    )

    return unless data["is_final"]

    recording = @room.current_recording
    return unless recording

    recording.transcript_segments.create!(
      participant: participant,
      text: data["text"],
      started_at: data["started_at"],
      source: :live
    )
  end

  private

  def find_authorized_participant(participant_id)
    participant = @room.participants.find_by(id: participant_id)
    return unless participant&.accepted?
    return unless current_participant_ids.include?(participant.id)

    participant
  end
end
