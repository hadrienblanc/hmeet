require "test_helper"

class ChatChannelTest < ActionCable::Channel::TestCase
  fixtures :users, :rooms, :participants

  setup do
    @room = rooms(:one)
    @participant = participants(:host_one)
  end

  test "subscribes to room chat stream" do
    subscribe(room_code: @room.code)

    assert subscription.confirmed?
    assert_has_stream "chat_#{@room.code}"
  end

  test "rejects subscription with invalid room code" do
    subscribe(room_code: "invalid")

    assert subscription.rejected?
  end

  test "rejects subscription without room code" do
    subscribe(room_code: nil)

    assert subscription.rejected?
  end

  test "send_message creates chat message and broadcasts" do
    subscribe(room_code: @room.code)

    assert_difference "ChatMessage.count", 1 do
      assert_broadcasts "chat_#{@room.code}", 1 do
        perform :send_message, {
          participant_id: @participant.id,
          content: "Hello everyone!"
        }
      end
    end

    message = ChatMessage.last
    assert_equal @room, message.room
    assert_equal @participant, message.participant
    assert_equal "Hello everyone!", message.content
  end

  test "send_message does nothing with invalid participant" do
    subscribe(room_code: @room.code)

    assert_no_difference "ChatMessage.count" do
      perform :send_message, {
        participant_id: 99999,
        content: "Hello"
      }
    end
  end

  test "send_message does nothing with participant from another room" do
    other_room = Room.create!(user: users(:one), code: "othercode")
    other_participant = other_room.participants.create!(user: users(:two), status: :accepted)

    subscribe(room_code: @room.code)

    assert_no_difference "ChatMessage.count" do
      perform :send_message, {
        participant_id: other_participant.id,
        content: "Hello"
      }
    end
  end

  test "broadcast includes sender name and timestamp" do
    subscribe(room_code: @room.code)

    perform :send_message, {
      participant_id: @participant.id,
      content: "Test message"
    }

    message = ChatMessage.last
    expected_broadcast = {
      sender: @participant.display_name,
      content: "Test message",
      timestamp: message.created_at.strftime("%H:%M")
    }

    assert_broadcasts "chat_#{@room.code}", 1
  end
end
