require "test_helper"

class ApplicationCable::ConnectionTest < ActionCable::Connection::TestCase
  fixtures :users, :rooms, :participants

  test "connects with authenticated user" do
    user = users(:one)
    connect env: { "warden" => OpenStruct.new(user: user) }
    assert_includes connection.current_participant_ids, participants(:host_one).id
  end

  test "rejects connection without any participant" do
    assert_reject_connection do
      connect
    end
  end

  test "connects with guest session" do
    participant = participants(:guest_one)
    connect session: { "participant_#{rooms(:one).id}" => participant.id }
    assert_includes connection.current_participant_ids, participant.id
  end
end
