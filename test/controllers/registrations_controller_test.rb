require "test_helper"

class RegistrationsControllerTest < ActionDispatch::IntegrationTest
  test "renders new registration page" do
    get new_registration_path
    assert_response :success
    assert_select "h1", /Criar Conta Zurex Vida/
  end

  test "creates broker account and signs in automatically" do
    assert_difference("User.count", 1) do
      post registration_path, params: {
        user: {
          name: "Helena Martins",
          email_address: "helena@zurex.com.br",
          phone: "(11) 99111-2222",
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end

    assert_redirected_to root_path
    follow_redirect!
    assert_response :success
    assert_select "h1", /Sua carteira Zurex Vida está pronta/
  end

  test "renders validation errors when registration is invalid" do
    assert_no_difference("User.count") do
      post registration_path, params: {
        user: {
          name: "",
          email_address: "invalid",
          password: "123",
          password_confirmation: "456"
        }
      }
    end
    assert_response :unprocessable_entity
  end
end
