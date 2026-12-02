require "application_system_test_case"

class ZurexFlowsTest < ApplicationSystemTestCase
  SCREENSHOT_DIR = Rails.root.join("tmp/walkthrough_shots")

  test "theme toggle works for a user whose preference follows the system" do
    users(:one).update!(theme_preference: "system")

    visit new_session_path
    fill_in "E-mail", with: users(:one).email_address
    fill_in "Senha", with: "password"
    click_button "Entrar na Carteira"
    assert_text "CAPITAL SOB PROTEÇÃO"

    # Headless Chrome reports a light color scheme: the label must be set on connect (it stayed "Tema" when it crashed).
    assert_selector "[data-theme-target='label']", text: "Escuro"
    click_button "theme_toggle_button"
    assert_selector "[data-theme-target='label']", text: "Claro"
    assert page.evaluate_script("document.documentElement.classList.contains('dark')")
  end

  test "broker logs in, toggles dark mode, creates policy with beneficiary warning, pays installment via Hotwire, and uses Radar & WhatsApp" do
    visit new_session_path
    assert_text "Zurex Vida"

    fill_in "E-mail", with: users(:one).email_address
    fill_in "Senha", with: "password"
    click_button "Entrar na Carteira"

    assert_text "CAPITAL SOB PROTEÇÃO"
    assert_text "Espaço privado sincronizado"
    assert_selector "[data-theme-target='label']", text: "Escuro"
    save_walkthrough_shot("01_dashboard_light.png")

    # Toggle Dark Mode via Stimulus theme controller (verifies negative logo switch)
    click_button "theme_toggle_button"
    assert_selector "[data-theme-target='label']", text: "Claro"
    assert page.evaluate_script("document.documentElement.classList.contains('dark')")
    save_walkthrough_shot("02_dashboard_dark.png")

    # Switch back to Light Mode for crisp form capture
    click_button "theme_toggle_button"
    assert_selector "[data-theme-target='label']", text: "Escuro"

    # Navigate to New Policy and test live Stimulus beneficiary sum warning (!= 100%)
    click_link "+ Nova Apólice"
    assert_text "Nova Apólice de Vida Individual"

    fill_in "Nome completo do segurado *", with: "Rodrigo Santoro"
    fill_in "WhatsApp / Telefone", with: "(11) 99555-4433"
    fill_in "Renda anual estimada (R$)", with: "300000"
    fill_in "Seguradora *", with: "Prudential"
    fill_in "Produto *", with: "Vida Vitalícia Zurex"
    fill_in "Capital segurado (R$) *", with: "1200000"
    fill_in "Valor da parcela (R$) *", with: "650"

    fill_in "Nome do beneficiário", with: "Juliana Santoro"
    find("[data-beneficiary-percentage]").fill_in with: "70"

    assert_text "Soma: 70%"
    assert_text "a soma dos percentuais dos beneficiários não fecha 100%"

    click_button "Cadastrar Apólice e Gerar Parcelas"

    assert_text "Apólice cadastrada com sucesso!"
    assert_text "Rodrigo Santoro"
    assert_text "Nota de saúde:"

    # Mark first installment as paid via Turbo Stream without full page reload
    within("#policy_installments_list") do
      first("button", text: "Marcar como paga").click
      assert_button "Desfazer baixa"
    end

    # Add manual note via Turbo Stream
    fill_in "policy_note[body]", with: "Primeira parcela confirmada via PIX."
    click_button "Adicionar anotação"
    assert_text "Primeira parcela confirmada via PIX."
    save_walkthrough_shot("03_policy_tracking.png")

    # Check Radar & open WhatsApp Ready Message modal via Turbo Frame
    within("#app_sidebar") { click_link "Radar de Ações" }
    assert_text "Radar de Ações"
    assert_text "Rodrigo Santoro — Ajustar beneficiários"
    save_walkthrough_shot("04_radar_priorities.png")

    first("a", text: "WhatsApp").click
    within("#modal_frame") do
      assert_text "Mensagem Pronta • WhatsApp"
      save_walkthrough_shot("05_whatsapp_modal.png")
      click_link "Parabéns de aniversário"
      assert_text "Parabéns pelo seu aniversário"
      find("button[aria-label='Fechar modal']").click
    end

    # Check Protection Gap simulator
    within("#app_sidebar") { click_link "Lacuna de Proteção" }
    assert_text "Prioridade de Abordagem"
    assert_text "Rodrigo Santoro"
    save_walkthrough_shot("06_protection_gap.png")

    # Policy listing: switch to table view, filter, and keep the table
    within("#app_sidebar") { click_link "Apólices" }
    within("#policies_list") { click_link "Lista" }
    assert_selector "#policies_list table tbody tr", text: "Rodrigo Santoro"
    fill_in "q", with: "Prudential"
    click_button "Filtrar"
    assert_selector "#policies_list table tbody tr", text: "Rodrigo Santoro"
    save_walkthrough_shot("06a_policies_list_view.png")
    within("#policies_list") { click_link "Cards" }
    assert_selector "#policies_list article", text: "Rodrigo Santoro"

    # Sidebar collapses to an icon rail, survives a full reload, and expands again
    find("button[title='Recolher ou expandir menu lateral']").click
    assert_selector "#app_sidebar[data-collapsed='true']"
    assert_selector "html.sidebar-collapsed"
    visit current_path
    assert_selector "html.sidebar-collapsed"
    assert_operator page.evaluate_script("document.querySelector('#app_sidebar').getBoundingClientRect().width"), :<=, 80
    save_walkthrough_shot("06b_sidebar_collapsed.png")
    find("button[title='Recolher ou expandir menu lateral']").click
    assert_selector "#app_sidebar[data-collapsed='false']"
    assert_no_selector "html.sidebar-collapsed"

    # Mobile drawer opens from the hamburger and closes with Escape
    page.driver.browser.manage.window.resize_to(400, 850)
    find("button[aria-label='Abrir menu']").click
    assert_selector "#app_mobile_drawer a", text: "Radar de Ações"
    find("body").send_keys(:escape)
    assert_no_selector "#app_mobile_drawer a", text: "Radar de Ações"
    page.driver.browser.manage.window.resize_to(1400, 900)

    # Check Configurações & RBAC
    within("#app_sidebar") { click_link "Configurações & RBAC" }
    assert_text "Tabela de Comissão e Parâmetros"
    fill_in "Comissão 1º Ano (%)", with: "55"
    click_button "Salvar Configurações"
    assert_text "Preferências e percentuais salvos com sucesso!"
  end

  private

  def save_walkthrough_shot(filename)
    FileUtils.mkdir_p(SCREENSHOT_DIR)
    page.save_screenshot(SCREENSHOT_DIR.join(filename).to_s)
  end
end
