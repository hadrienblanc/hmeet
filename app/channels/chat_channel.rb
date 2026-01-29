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

    participant = @room.participants.find_by(id: data["participant_id"])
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
end
