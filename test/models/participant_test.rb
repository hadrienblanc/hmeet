require "test_helper"

class ParticipantTest < ActiveSupport::TestCase
  fixtures :users, :rooms, :participants

  setup do
    @room = rooms(:one)
    @user = users(:one)
  end

  test "status enum" do
    participant = Participant.new(room: @room, user: @user, status: :pending)
    assert participant.pending?

    participant.status = :accepted
    assert participant.accepted?

    participant.status = :rejected
    assert participant.rejected?
  end

  test "display_name returns email for user" do
    participant = participants(:host_one)
    assert_equal @user.email, participant.display_name
  end

  test "display_name returns guest_name for guest" do
    participant = participants(:guest_one)
    assert_equal "Guest User", participant.display_name
  end

  test "guest? returns true for guest participant" do
    participant = participants(:guest_one)
    assert participant.guest?
  end

  test "guest? returns false for user participant" do
    participant = participants(:host_one)
    assert_not participant.guest?
  end

  test "requires guest_name when no user" do
    participant = Participant.new(room: @room, status: :pending)
    assert_not participant.valid?
    assert_includes participant.errors[:guest_name], "can't be blank"
  end

  test "guest_name length is capped at 50 chars" do
    participant = Participant.new(room: @room, guest_name: "a" * 51, status: :pending)
    assert_not participant.valid?
    assert_includes participant.errors[:guest_name], "is too long (maximum is 50 characters)"
  end

  test "guest_name of exactly 50 chars is valid" do
    participant = Participant.new(room: @room, guest_name: "a" * 50, status: :pending)
    assert participant.valid?
  end

  test "does not require guest_name when user present" do
    participant = Participant.new(room: @room, user: users(:two), status: :pending)
    assert participant.valid?
  end

  test "hosts scope" do
    hosts = @room.participants.hosts
    assert_equal 1, hosts.count
    assert hosts.first.host?
  end

  test "guest gets a session_token on create" do
    guest = @room.participants.create!(guest_name: "Alice", status: :pending)
    assert_not_nil guest.session_token
    assert guest.session_token.length >= 32
  end

  test "user participant does not get a session_token" do
    participant = @room.participants.create!(user: users(:two), status: :pending)
    assert_nil participant.session_token
  end

  test "session_token is unique" do
    guest1 = @room.participants.create!(guest_name: "Alice", status: :pending)
    guest2 = @room.participants.create!(guest_name: "Bob", status: :pending)
    assert_not_equal guest1.session_token, guest2.session_token
  end
end
