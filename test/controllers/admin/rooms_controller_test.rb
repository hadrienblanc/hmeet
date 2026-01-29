require "test_helper"

class Admin::RoomsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  fixtures :users, :rooms

  setup do
    @user = users(:one)
  end

  test "requires authentication" do
    get admin_rooms_path
    assert_redirected_to new_user_session_path
  end

  test "index shows all rooms" do
    sign_in @user

    get admin_rooms_path
    assert_response :success
    assert_select "table"
  end
end
