require "application_system_test_case"

class CrmFlowsTest < ApplicationSystemTestCase
  SCREENSHOT_DIR = Rails.root.join("tmp/walkthrough_shots")

  test "admin configures funnel stages with the color picker, then works a deal on the sales board" do
    visit new_session_path
    fill_in "E-mail", with: users(:one).email_address
    fill_in "Senha", with: "password"
    click_button "Entrar na Carteira"
    assert_text "CAPITAL SOB PROTEÇÃO"

    within("#app_sidebar") { click_link "Fases do CRM" }
    assert_selector "h1", text: "Fases do CRM"
    save_shot("13_crm_pipelines.png")
    click_link "pipeline_card_sales"
    assert_selector "h1", text: "Funil de Vendas"

    # New stage in the modal: color from Pickr, placed in 6th position.
    click_link "+ Nova fase"
    within("[role=dialog]") do
      fill_in "Nome", with: "Aguardando documentos"
      find("button[aria-label='Escolher outra cor']").click
    end
    within(".pcr-app.visible") do
      find(".pcr-result").set("#14B8A6")
      find(".pcr-save").click
    end
    within("[role=dialog]") do
      assert_field "crm_stage_color", with: "#14B8A6"
      select "6ª posição", from: "Posição no funil"
      save_shot("14_crm_stage_modal.png")
      click_button "Adicionar fase"
    end
    assert_text "Fase \"Aguardando documentos\" adicionada."
    assert_no_selector "[role=dialog]"

    new_stage = crm_pipelines(:sales).stages.find_by!(name: "Aguardando documentos")
    assert_equal [ "#14B8A6", 6 ], [ new_stage.color, new_stage.position ]
    within("#crm_stage_#{new_stage.id}") { assert_text "6" }

    # Edit from the row: a palette swatch and a new result; Esc-free close via Cancelar first.
    within("#crm_stage_#{new_stage.id}") { click_link "Editar" }
    within("[role=dialog]") { click_button "Cancelar" }
    assert_no_selector "[role=dialog]"
    within("#crm_stage_#{new_stage.id}") { click_link "Editar" }
    within("[role=dialog]") do
      find("button[aria-label='Cor #A855F7']").click
      assert_field "crm_stage_color", with: "#A855F7"
      click_button "Salvar"
    end
    assert_text "Fase \"Aguardando documentos\" atualizada."
    assert_equal "#A855F7", new_stage.reload.color
    save_shot("15_crm_pipeline_page.png")

    # Sales board: the new column carries its color; create a lead and move it.
    within("#app_sidebar") { click_link "Funil de Vendas" }
    assert_selector "h1", text: "Funil de Vendas"
    assert_selector "#deal_column_#{new_stage.id}[style*='#A855F7']"

    click_link "+ Nova oportunidade"
    fill_in "Título *", with: "Residencial da casa de praia"
    fill_in "Nome do contato", with: "Otávio Prado"
    fill_in "Produto de interesse", with: "Seguro Residencial"
    fill_in "Prêmio anual estimado (R$)", with: "1500"
    click_button "Criar oportunidade"
    assert_text "Oportunidade \"Residencial da casa de praia\" criada em Lead."

    deal = Deal.find_by!(title: "Residencial da casa de praia")
    within("#card_deal_#{deal.id}") { select "Aguardando documentos", from: "deal_stage_select_#{deal.id}" }
    within("#deal_column_#{new_stage.id}") { assert_text "Otávio Prado" }
    save_shot("16_sales_board.png")

    within("#card_deal_#{deal.id}") { select "Ganho", from: "deal_stage_select_#{deal.id}" }
    within("#card_deal_#{deal.id}") { assert_link "Cliente" }
    assert deal.reload.closed_at
  end

  private

  def save_shot(name)
    FileUtils.mkdir_p(SCREENSHOT_DIR)
    page.save_screenshot(SCREENSHOT_DIR.join(name).to_s)
  end
end
