require "test_helper"

class UserManagementAndProfileTest < ActionDispatch::IntegrationTest
  # --- Usuários (admin CRUD) ---

  test "admin lists users with edit and remove actions, and brokers cannot open the screen" do
    sign_in_as users(:two)
    get admin_users_path
    assert_redirected_to root_path

    sign_in_as users(:one)
    get admin_users_path
    assert_response :success
    assert_select "tr[id=?]", "user_#{users(:two).id}" do
      assert_select "a[href=?]", edit_admin_user_path(users(:two))
    end
    # Portal login without business data can be removed; the admin's own row and owners of a portfolio cannot.
    assert_select "tr[id=?]", "user_#{users(:mariana_portal).id}" do
      assert_select "form[action=?] button", admin_user_path(users(:mariana_portal)), text: "Remover"
    end
    assert_select "tr[id=?]", "user_#{users(:one).id}" do
      assert_select "form[action=?]", admin_user_path(users(:one)), count: 0
    end
    assert_select "tr[id=?]", "user_#{users(:two).id}" do
      assert_select "form[action=?]", admin_user_path(users(:two)), count: 0
      assert_select "span[title*=?]", "cliente(s)"
    end
  end

  test "admin creates a team member, with validation errors re-rendered in the form" do
    sign_in_as users(:one)
    get new_admin_user_path
    assert_response :success

    assert_no_difference("User.count") do
      post admin_users_path, params: { user: { name: "Sem Senha", email_address: "sem.senha@zurex.com.br", role_id: roles(:broker).id } }
    end
    assert_response :unprocessable_entity
    assert_match "precisa ser informada", response.body

    assert_no_difference("User.count") do
      post admin_users_path, params: { user: { name: "Curta", email_address: "curta@zurex.com.br", password: "123", password_confirmation: "123" } }
    end
    assert_response :unprocessable_entity

    assert_difference("User.count", 1) do
      post admin_users_path, params: {
        user: { name: "Nova Admin", email_address: "nova.admin@zurex.com.br", phone: "(17) 90000-0000",
                password: "senha-forte", password_confirmation: "senha-forte", role_id: roles(:admin).id, active: "1" }
      }
    end
    assert_redirected_to admin_users_path
    created = User.find_by!(email_address: "nova.admin@zurex.com.br")
    assert created.admin?
    assert created.authenticate("senha-forte")
  end

  test "admin cannot create or promote a user into the portal client role" do
    sign_in_as users(:one)
    post admin_users_path, params: {
      user: { name: "Falso Cliente", email_address: "falso@zurex.com.br", password: "password123", role_id: roles(:client).id }
    }
    assert User.find_by!(email_address: "falso@zurex.com.br").broker?

    patch admin_user_path(users(:two)), params: { user: { role_id: roles(:client).id } }
    assert users(:two).reload.broker?
  end

  test "admin edits another user's personal data, role and password, ending that user's sessions" do
    target = users(:two)
    target_session = target.sessions.create!
    sign_in_as users(:one)

    get edit_admin_user_path(target)
    assert_response :success

    patch admin_user_path(target), params: {
      user: { name: "Camila Rocha Lima", email_address: "camila@zurex.com.br", phone: "(11) 97777-0000",
              role_id: roles(:admin).id, password: "nova-senha-1", password_confirmation: "nova-senha-1" }
    }
    assert_redirected_to admin_users_path

    target.reload
    assert_equal "Camila Rocha Lima", target.name
    assert_equal "camila@zurex.com.br", target.email_address
    assert target.admin?
    assert target.authenticate("nova-senha-1")
    assert_not Session.exists?(target_session.id)
  end

  test "editing without a new password keeps the current one and the user's sessions" do
    target = users(:two)
    target_session = target.sessions.create!
    sign_in_as users(:one)

    patch admin_user_path(target), params: { user: { name: "Camila R.", password: "", password_confirmation: "" } }
    assert_redirected_to admin_users_path
    assert target.reload.authenticate("password")
    assert Session.exists?(target_session.id)
  end

  test "invalid edits re-render the form and the admin cannot change their own role" do
    sign_in_as users(:one)

    patch admin_user_path(users(:two)), params: { user: { email_address: users(:one).email_address } }
    assert_response :unprocessable_entity

    patch admin_user_path(users(:one)), params: { user: { role_id: roles(:broker).id } }
    assert_redirected_to edit_admin_user_path(users(:one))
    assert users(:one).reload.admin?
  end

  test "deactivating a user ends their open sessions" do
    target = users(:two)
    target_session = target.sessions.create!
    sign_in_as users(:one)

    patch admin_user_path(target), params: { user: { active: "0" } }
    assert_redirected_to admin_users_path
    assert_not target.reload.active?
    assert_not Session.exists?(target_session.id)
  end

  test "admin removes a user without business data, keeping the client record of a portal login" do
    portal_user = users(:mariana_portal)
    client = portal_user.client_profile
    sign_in_as users(:one)

    assert_difference("User.count", -1) do
      delete admin_user_path(portal_user)
    end
    assert_redirected_to admin_users_path
    assert Client.exists?(client.id)
    assert_nil client.reload.portal_user
  end

  test "users with a portfolio or history cannot be removed, and nobody can remove themselves" do
    sign_in_as users(:one)

    assert_no_difference([ "User.count", "Client.count", "Policy.count" ]) do
      delete admin_user_path(users(:two))
    end
    assert_redirected_to admin_users_path
    assert_match "Desative o acesso", flash[:alert]

    assert_no_difference("User.count") { delete admin_user_path(users(:one)) }
    assert_match "sua própria conta", flash[:alert]
  end

  test "brokers cannot remove users" do
    sign_in_as users(:two)
    assert_no_difference("User.count") { delete admin_user_path(users(:mariana_portal)) }
  end

  # --- Meu perfil (staff) ---

  test "broker updates own name and phone from Meu perfil" do
    sign_in_as users(:two)
    get profile_path
    assert_response :success
    assert_select "input[name=?][value=?]", "user[name]", "Camila Rocha"

    patch profile_path, params: { user: { name: "Camila Rocha Souza", phone: "(11) 95555-1234", email_address: users(:two).email_address } }
    assert_redirected_to profile_path
    assert_equal "Camila Rocha Souza", users(:two).reload.name
    assert_equal "(11) 95555-1234", users(:two).phone
  end

  test "changing the login e-mail requires the current password" do
    sign_in_as users(:two)

    patch profile_path, params: { user: { name: "Camila Rocha", email_address: "camila.nova@zurex.com.br" } }
    assert_response :unprocessable_entity
    assert_match "confirme sua senha atual", response.body
    assert_equal "two@zurex.com.br", users(:two).reload.email_address

    patch profile_path, params: { user: { name: "Camila Rocha", email_address: "camila.nova@zurex.com.br", current_password: "password" } }
    assert_redirected_to profile_path
    assert_equal "camila.nova@zurex.com.br", users(:two).reload.email_address
  end

  test "invalid personal data is re-rendered without touching the signed-in user" do
    sign_in_as users(:two)
    patch profile_path, params: { user: { name: "" } }
    assert_response :unprocessable_entity
    assert_select "a#sidebar_profile_link", text: /Camila Rocha/
    assert_equal "Camila Rocha", users(:two).reload.name
  end

  test "staff changes own password with the current one, keeping this session and ending the others" do
    user = users(:two)
    other_session = user.sessions.create!
    sign_in_as user

    patch password_profile_path, params: { password_change: { current_password: "errada", password: "nova-senha-1", password_confirmation: "nova-senha-1" } }
    assert_response :unprocessable_entity
    assert_match "A senha atual não confere", response.body

    patch password_profile_path, params: { password_change: { current_password: "password", password: "nova-senha-1", password_confirmation: "outra" } }
    assert_response :unprocessable_entity
    assert user.reload.authenticate("password")

    patch password_profile_path, params: { password_change: { current_password: "password", password: "", password_confirmation: "" } }
    assert_response :unprocessable_entity
    assert_match "Informe a nova senha", response.body

    patch password_profile_path, params: { password_change: { current_password: "password", password: "nova-senha-1", password_confirmation: "nova-senha-1" } }
    assert_redirected_to profile_path
    assert user.reload.authenticate("nova-senha-1")
    assert_not Session.exists?(other_session.id)

    get profile_path
    assert_response :success
  end

  test "portal clients are sent to the portal profile instead of the staff one" do
    sign_in_as users(:mariana_portal)
    get profile_path
    assert_redirected_to portal_root_path

    patch profile_path, params: { user: { name: "Outro Nome" } }
    assert_equal "Mariana Costa", users(:mariana_portal).reload.name
  end

  # --- Meu perfil (portal do cliente) ---

  test "portal client sees access data and changes own password" do
    user = users(:mariana_portal)
    sign_in_as user

    get portal_root_path
    assert_select "a[href=?]", portal_profile_path, text: "Meu perfil"

    get portal_profile_path
    assert_response :success
    assert_match user.email_address, response.body
    assert_select "input[name=?]", "user[name]", count: 0

    patch password_portal_profile_path, params: { password_change: { current_password: "errada", password: "cliente-novo", password_confirmation: "cliente-novo" } }
    assert_response :unprocessable_entity

    patch password_portal_profile_path, params: { password_change: { current_password: "password", password: "cliente-novo", password_confirmation: "cliente-novo" } }
    assert_redirected_to portal_profile_path
    assert user.reload.authenticate("cliente-novo")
  end

  test "staff cannot use the portal profile" do
    sign_in_as users(:two)
    get portal_profile_path
    assert_redirected_to root_path
  end
end
