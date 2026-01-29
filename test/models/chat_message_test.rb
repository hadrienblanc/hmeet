require "test_helper"

class ChatMessageTest < ActiveSupport::TestCase
  fixtures :users, :rooms, :participants

  setup do
    @room = rooms(:one)
    @participant = participants(:host_one)
  end

  test "valid with room, participant and content" do
    message = ChatMessage.new(room: @room, participant: @participant, content: "Hello")
    assert message.valid?
  end

  test "invalid without content" do
    message = ChatMessage.new(room: @room, participant: @participant, content: nil)
    assert_not message.valid?
    assert_includes message.errors[:content], "can't be blank"
  end

  test "invalid with blank content" do
    message = ChatMessage.new(room: @room, participant: @participant, content: "")
    assert_not message.valid?
  end

  test "invalid without room" do
    message = ChatMessage.new(participant: @participant, content: "Hello")
    assert_not message.valid?
  end

  test "invalid without participant" do
    message = ChatMessage.new(room: @room, content: "Hello")
    assert_not message.valid?
  end

  test "recent scope returns last 50 messages ordered by created_at" do
    60.times do |i|
      @room.chat_messages.create!(participant: @participant, content: "Message #{i}")
    end

    recent = @room.chat_messages.recent

    assert_equal 50, recent.size
    assert_equal "Message 10", recent.first.content
    assert_equal "Message 59", recent.last.content
  end

  test "belongs to room" do
    message = @room.chat_messages.create!(participant: @participant, content: "Test")
    assert_equal @room, message.room
  end

  test "belongs to participant" do
    message = @room.chat_messages.create!(participant: @participant, content: "Test")
    assert_equal @participant, message.participant
  end
end
