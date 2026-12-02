require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  setup { @user = users(:one) }

  test "new" do
    get new_session_path
    assert_response :success
  end

  test "create with valid staff credentials redirects to dashboard" do
    post session_path, params: { email_address: @user.email_address, password: "password" }

    assert_redirected_to root_path
    assert cookies[:session_id]
  end

  test "create with valid portal client credentials redirects to client portal" do
    client_user = users(:mariana_portal)
    post session_path, params: { email_address: client_user.email_address, password: "password" }

    assert_redirected_to portal_root_path
    assert cookies[:session_id]
  end

  test "blocks login when user is inactive or past deactivates_on date" do
    client_user = users(:mariana_portal)
    client_user.update!(active: false)

    post session_path, params: { email_address: client_user.email_address, password: "password" }
    assert_redirected_to new_session_path
    assert_nil cookies[:session_id]

    client_user.update!(active: true, deactivates_on: Date.current)
    post session_path, params: { email_address: client_user.email_address, password: "password" }
    assert_redirected_to new_session_path
    assert_nil cookies[:session_id]
  end

  test "create with invalid credentials" do
    post session_path, params: { email_address: @user.email_address, password: "wrong" }

    assert_redirected_to new_session_path
    assert_nil cookies[:session_id]
  end

  test "destroy" do
    sign_in_as(@user)

    delete session_path

    assert_redirected_to new_session_path
    assert_empty cookies[:session_id]
  end
end
