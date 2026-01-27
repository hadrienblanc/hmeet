require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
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
end
