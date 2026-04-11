class ChatChannel < ApplicationCable::Channel
  def subscribed
    @room = Room.find_by(code: params[:room_code])
    return reject unless @room

    stream_from "chat_#{@room.code}"
  end

  def unsubscribed
  end

  def send_message(data)
    return unless @room

    participant = find_authorized_participant(data["participant_id"])
    return unless participant

    message = @room.chat_messages.create!(
      participant: participant,
      content: data["content"]
    )

    ActionCable.server.broadcast("chat_#{@room.code}", {
      sender: message.participant.display_name,
      content: message.content,
      timestamp: message.created_at.strftime("%H:%M")
    })
  end

  private

  def find_authorized_participant(participant_id)
    participant = @room.participants.find_by(id: participant_id)
    return unless participant&.accepted?
    return unless current_participant_ids.include?(participant.id)

    participant
  end
end
