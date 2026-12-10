require "application_system_test_case"

class Phase2FlowsTest < ApplicationSystemTestCase
  SCREENSHOT_DIR = Rails.root.join("tmp/walkthrough_shots")

  test "broker manages client follow-ups and invite link, moves policy on Kanban, and client accesses Portal via shareable link" do
    # Prepare an active policy with upcoming anniversary in 18 days so it shows clearly on Kanban
    anniv_policy = policies(:overdue_policy)
    anniv_policy.update!(
      effective_from: Date.current - 1.year + 18.days,
      effective_until: Date.current + 18.days,
      shared_with_client: true,
      crm_stage: nil
    )

    visit new_session_path
    fill_in "E-mail", with: users(:one).email_address
    fill_in "Senha", with: "password"
    click_button "Entrar na Carteira"

    # 1. Navigate to Clientes, open Eduardo, create Follow-up via Hotwire & generate Individual Invite Link
    within("#app_sidebar") { click_link "Clientes & Follow-ups" }
    assert_text "Clientes e Acesso ao Portal"

    # Switch the client listing to a table inside its Turbo Frame, then back to cards
    within("#clients_list") { click_link "Lista" }
    assert_selector "#clients_list table tbody tr", text: "Eduardo Almeida"
    assert_current_path(/view=list/)
    save_shot("07a_clients_list_view.png")
    within("#clients_list") { click_link "Cards" }
    assert_selector "#clients_list article", text: "Eduardo Almeida"

    click_link "Eduardo Almeida"
    assert_text "Tarefas e follow-ups"

    within("#client_tasks") { click_link "+ Nova tarefa" }
    within("[role=dialog]") do
      assert_select "Cliente ou lead do CRM", selected: "Eduardo Almeida"
      fill_in "Título *", with: "Ligar para alinhar renovação anual"
      click_button "Criar tarefa"
    end
    assert_no_selector "[role=dialog]"
    within("#client_tasks") { assert_text "Ligar para alinhar renovação anual" }

    click_button "Gerar Link Individual de Convite"
    assert_text "Link de cadastro gerado!"
    save_shot("07_client_followups_and_portal_invite.png")

    invite_link = ClientRegistrationLink.individual_invite.order(:id).last
    assert_not_nil invite_link

    # 2. Navigate to Kanban de Aniversários and move policy stage
    within("#app_sidebar") { click_link "Kanban Aniversários" }
    assert_text "Kanban de Aniversários das Apólices"
    assert_text "Eduardo Almeida"

    within("#kanban_card_policy_#{anniv_policy.id}") do
      select "Contato Feito", from: "stage_select_#{anniv_policy.id}"
    end
    within("#kanban_column_#{crm_stages(:renewals_3).id}") do
      assert_text "Eduardo Almeida"
    end
    save_shot("08_anniversary_kanban.png")

    # Sign out broker
    within("#app_sidebar") { click_button "Sair" }
    assert_text "Sessão encerrada"

    # 3. Client opens the shareable invite link, creates credentials, and lands in the Client Portal!
    visit public_client_onboarding_path(invite_link.token)
    assert_text "Ative seu Acesso ao Portal do Cliente"
    save_shot("09_public_onboarding_link.png")

    fill_in "Seu e-mail de login *", with: "eduardo.portal@zurex.com.br"
    fill_in "Criar senha *", with: "cliente123"
    fill_in "Confirmar senha *", with: "cliente123"
    click_button "Concluir Cadastro e Acessar Portal"

    assert_text "Portal do Cliente"
    assert_text "Suas Apólices Compartilhadas"
    assert_text "Horizonte Vida"
    save_shot("10_client_portal_view.png")
  end

  private

  def save_shot(filename)
    FileUtils.mkdir_p(SCREENSHOT_DIR)
    page.save_screenshot(SCREENSHOT_DIR.join(filename).to_s)
  end
end
