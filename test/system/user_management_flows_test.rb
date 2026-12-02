require "application_system_test_case"

class UserManagementFlowsTest < ApplicationSystemTestCase
  SCREENSHOT_DIR = Rails.root.join("tmp/walkthrough_shots")

  test "admin creates, edits and removes a user, then changes own data and password from Meu perfil" do
    visit new_session_path
    fill_in "E-mail", with: users(:one).email_address
    fill_in "Senha", with: "password"
    click_button "Entrar na Carteira"
    assert_text "CAPITAL SOB PROTEÇÃO"

    within("#app_sidebar") { click_link "Usuários" }
    assert_selector "h1", text: "Usuários"
    save_shot("10_users_index.png")

    click_link "+ Novo usuário"
    fill_in "Nome completo *", with: "Bruna Assistente"
    fill_in "E-mail de acesso *", with: "bruna@zurex.com.br"
    fill_in "Telefone / WhatsApp", with: "(17) 98888-1111"
    select "Corretor", from: "Perfil"
    fill_in "Senha *", with: "senha-inicial"
    fill_in "Confirme a senha", with: "senha-inicial"
    save_shot("11_users_new.png")
    click_button "Cadastrar usuário"
    assert_text "Usuário Bruna Assistente (Corretor) criado."

    bruna = User.find_by!(email_address: "bruna@zurex.com.br")
    within("#user_#{bruna.id}") { click_link "Editar" }
    fill_in "Nome completo *", with: "Bruna Assistente Lima"
    select "Administrador", from: "Perfil"
    click_button "Salvar alterações"
    assert_text "Usuário Bruna Assistente Lima atualizado."
    within("#user_#{bruna.id}") { assert_text "Administrador" }

    accept_confirm(/Remover definitivamente o login de Bruna Assistente Lima/) do
      within("#user_#{bruna.id}") { click_button "Remover" }
    end
    assert_text "Usuário Bruna Assistente Lima removido."
    assert_no_selector "#user_#{bruna.id}"

    # Meu perfil from the signed-in user card
    within("#app_sidebar") { click_link "sidebar_profile_link" }
    assert_selector "h1", text: "Meu perfil"
    fill_in "Telefone / WhatsApp", with: "(17) 99000-0000"
    click_button "Salvar dados pessoais"
    assert_text "Dados pessoais atualizados."
    save_shot("12_profile.png")

    fill_in "Senha atual", with: "password"
    fill_in "Nova senha", with: "minha-nova-senha"
    fill_in "Confirme a nova senha", with: "minha-nova-senha"
    click_button "Alterar senha"
    assert_text "Senha alterada."
    assert users(:one).reload.authenticate("minha-nova-senha")
  end

  private

  def save_shot(name)
    FileUtils.mkdir_p(SCREENSHOT_DIR)
    page.save_screenshot(SCREENSHOT_DIR.join(name).to_s)
  end
end
