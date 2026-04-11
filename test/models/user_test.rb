require "test_helper"

class UserTest < ActiveSupport::TestCase
  fixtures :users, :rooms, :participants

  setup do
    @user = users(:one)
  end

  test "has many rooms" do
    assert_includes @user.rooms, rooms(:one)
  end

  test "has many participants" do
    assert_includes @user.participants, participants(:host_one)
  end

  test "has many joined_rooms through participants" do
    assert_includes @user.joined_rooms, rooms(:one)
  end

  test "destroying user destroys rooms" do
    assert_difference "Room.count", -1 do
      @user.destroy
    end
  end

  test "destroying user destroys associated participants" do
    assert @user.participants.count > 0
    @user.destroy
    assert_equal 0, Participant.where(user: @user).count
  end

  test "email must be unique" do
    duplicate = User.new(email: @user.email, password: "password123")
    assert_not duplicate.valid?
    assert_includes duplicate.errors[:email], "has already been taken"
  end

  test "email must be present" do
    user = User.new(email: "", password: "password123")
    assert_not user.valid?
    assert_includes user.errors[:email], "can't be blank"
  end

  test "password must be present" do
    user = User.new(email: "new@example.com", password: "")
    assert_not user.valid?
    assert_includes user.errors[:password], "can't be blank"
  end

  test "password must be at least 6 characters" do
    user = User.new(email: "new@example.com", password: "12345")
    assert_not user.valid?
    assert_includes user.errors[:password], "is too short (minimum is 6 characters)"
  end

  test "valid user can be created" do
    user = User.new(email: "valid@example.com", password: "password123")
    assert user.valid?
  end
end
