require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  fixtures :users, :rooms, :participants

  setup do
    @user = users(:one)
  end

  test "should get index" do
    get root_url
    assert_response :success
  end

  test "index page shows main content" do
    get root_url
    assert_select "h1", "Visioconference simple"
    assert_select "button", "Nouvelle reunion"
  end

  test "navbar shows login link when not signed in" do
    get root_url
    assert_select "a[href=?]", new_user_session_path, text: "Se connecter"
  end

  test "my_rooms requires authentication" do
    get my_rooms_path
    assert_redirected_to new_user_session_path
  end

  test "my_rooms shows user rooms when signed in" do
    sign_in @user
    get my_rooms_path
    assert_response :success
    assert_select "h1", "Mes reunions"
  end

  test "my_rooms shows created rooms section" do
    sign_in @user
    get my_rooms_path
    assert_select "h2", "Creees par moi"
  end

  test "my_rooms shows joined rooms section" do
    sign_in @user
    get my_rooms_path
    assert_select "h2", "Rejointes"
  end

  test "my_rooms displays room code for created rooms" do
    sign_in @user
    get my_rooms_path
    assert_select ".text-sm.font-medium.text-gray-900", text: rooms(:one).code
  end

  test "navbar shows my rooms link when signed in" do
    sign_in @user
    get root_url
    assert_select "a[href=?]", my_rooms_path, text: "Mes reunions"
  end
end
