require "test_helper"

class CrmStagesAndDealsTest < ActionDispatch::IntegrationTest
  # --- Fases do CRM ---

  test "only roles with crm.manage open the funnels and their stages" do
    sign_in_as users(:two)
    get crm_pipelines_path
    assert_redirected_to root_path
    post crm_pipeline_stages_path(CrmPipeline::SALES), params: { crm_stage: { name: "Hack", color: "#000000" } }
    assert_not CrmStage.exists?(name: "Hack")

    sign_in_as users(:one)
    get crm_pipelines_path
    assert_response :success
    assert_select "a#pipeline_card_sales[href=?]", crm_pipeline_path("sales"), text: /6 fases · 3 oportunidades/
    assert_select "a#pipeline_card_renewals[href=?]", crm_pipeline_path("renewals"), text: /5 fases/
    assert_select "form[action*='/crm/']", count: 0 # cards are links; editing happens on each funnel's page
  end

  test "funnel page lists its stages as rows with edit and delete links, plus the board preview" do
    sign_in_as users(:one)
    get crm_pipeline_path("sales")
    assert_response :success

    assert_select "h1", "Funil de Vendas"
    assert_select "ol[data-controller=sortable][data-sortable-response-kind-value=turbo-stream] > li", 6
    assert_select "li#crm_stage_#{crm_stages(:sales_3).id}[data-sortable-update-url=?]", reorder_crm_stage_path(crm_stages(:sales_3)) do
      assert_select "a[href=?][data-turbo-frame=modal_frame]", edit_crm_stage_path(crm_stages(:sales_3)), text: "Editar"
      assert_select "a[href=?][data-turbo-frame=modal_frame][aria-label=?]", confirm_destroy_crm_stage_path(crm_stages(:sales_3)), "Excluir Cotação"
      assert_select "span", text: "1 card"
    end
    assert_select "section[aria-labelledby=board_preview_title] div[style*=?]", "#F43F5E"
    assert_select "li#crm_stage_#{crm_stages(:renewals_1).id}", count: 0
    assert_select "form[action*='/crm/']", count: 0 # no inline forms: editing opens the modal

    get crm_pipeline_path("unknown")
    assert_redirected_to crm_pipelines_path
  end

  test "new and edit open as a modal in the modal frame" do
    sign_in_as users(:one)

    get new_crm_pipeline_stage_path("sales"), headers: { "Turbo-Frame" => "modal_frame" }
    assert_response :success
    assert_select "turbo-frame#modal_frame [role=dialog]" do
      assert_select "h2", /Nova fase · Funil de Vendas/
      assert_select "form[action=?]", crm_pipeline_stages_path("sales")
      assert_select "select#crm_stage_position option[selected][value='7']"
      assert_select "button[data-color-picker-color-param]", CrmStage::PALETTE.size
    end

    get edit_crm_stage_path(crm_stages(:sales_3)), headers: { "Turbo-Frame" => "modal_frame" }
    assert_select "turbo-frame#modal_frame form[action=?]", crm_stage_path(crm_stages(:sales_3)) do
      assert_select "input[name=?][value=?]", "crm_stage[name]", "Cotação"
      assert_select "input[type=radio][value=open][checked]"
      assert_select "select#crm_stage_position option[selected][value='3']"
      assert_select "select#crm_stage_position option", 6
    end
  end

  test "adding a stage at a chosen position redraws the list, closes the modal and shows the notice" do
    sign_in_as users(:one)

    assert_no_difference("CrmStage.count") do
      post crm_pipeline_stages_path("sales"), params: { crm_stage: { name: "Lead", color: "#123" } }, as: :turbo_stream
    end
    assert_response :unprocessable_entity
    assert_select "turbo-frame#modal_frame [role=alert]", /já está em uso/

    assert_difference("CrmStage.count", 1) do
      post crm_pipeline_stages_path("sales"),
        params: { crm_stage: { name: "Documentação", color: "#14b8a6", outcome: "open", position: 2 } }, as: :turbo_stream
    end
    assert_response :success
    assert_match '<turbo-stream action="replace" target="pipeline_stages">', response.body
    assert_match '<turbo-stream action="update" target="modal_frame">', response.body
    assert_match "Fase &quot;Documentação&quot; adicionada.", response.body
    assert_equal %w[Lead Documentação Qualificação Cotação Proposta\ enviada Ganho Perdido], crm_pipelines(:sales).stages.reload.map(&:name)
    assert_equal "#14B8A6", crm_pipelines(:sales).stages.second.color

    # Without Turbo it redirects to the funnel page.
    post crm_pipeline_stages_path("sales"), params: { crm_stage: { name: "Contrato", color: "#000000", outcome: "won" } }
    assert_redirected_to crm_pipeline_path("sales")
    assert_equal "Contrato", crm_pipelines(:sales).stages.reload.last.name
  end

  test "editing renames, recolors and moves a stage; an invalid color re-renders the modal" do
    stage = crm_stages(:renewals_2)
    sign_in_as users(:one)

    patch crm_stage_path(stage), params: { crm_stage: { name: "Analisando", color: "#a855f7", outcome: "open", position: 4 } }, as: :turbo_stream
    assert_response :success
    assert_equal [ "Analisando", "#A855F7", 4 ], [ stage.reload.name, stage.color, stage.position ]

    # No position sent: the stage stays where it is.
    patch crm_stage_path(stage), params: { crm_stage: { name: "Em análise" } }, as: :turbo_stream
    assert_equal 4, stage.reload.position

    patch crm_stage_path(stage), params: { crm_stage: { color: "roxo" } }, as: :turbo_stream
    assert_response :unprocessable_entity
    assert_select "turbo-frame#modal_frame [role=alert]", /#RRGGBB/
    assert_equal "#A855F7", stage.reload.color
  end

  test "drag-and-drop reorder answers with a turbo stream that renumbers the list" do
    sign_in_as users(:one)

    patch reorder_crm_stage_path(crm_stages(:sales_4)), params: { crm_stage: { position: 1 } }, as: :turbo_stream
    assert_response :success
    assert_match '<turbo-stream action="replace" target="pipeline_stages">', response.body
    assert_equal "Proposta enviada", crm_pipelines(:sales).stages.reload.first.name

    patch reorder_crm_stage_path(crm_stages(:sales_4)), params: { crm_stage: { position: 4 } }
    assert_redirected_to crm_pipeline_path("sales")
    assert_equal "Lead", crm_pipelines(:sales).stages.reload.first.name
  end

  test "deleting asks where to move the cards, and an empty stage just goes" do
    sign_in_as users(:one)
    stage = crm_stages(:sales_1)

    get confirm_destroy_crm_stage_path(stage), headers: { "Turbo-Frame" => "modal_frame" }
    assert_select "turbo-frame#modal_frame" do
      assert_select "strong", "1 card"
      assert_select "select#target_stage_id option", 5
      assert_select "input[type=submit][value=?]", "Excluir e mover"
    end

    get confirm_destroy_crm_stage_path(crm_stages(:sales_6)), headers: { "Turbo-Frame" => "modal_frame" }
    assert_select "turbo-frame#modal_frame select", count: 0
    assert_select "input[type=submit][value=?]", "Excluir"

    delete crm_stage_path(stage), as: :turbo_stream
    assert_response :unprocessable_entity
    assert_select "turbo-frame#modal_frame [role=alert]", /Escolha outra fase/
    assert CrmStage.exists?(stage.id)

    delete crm_stage_path(stage), params: { target_stage_id: crm_stages(:sales_2).id }, as: :turbo_stream
    assert_response :success
    assert_not CrmStage.exists?(stage.id)
    assert_equal crm_stages(:sales_2), deals(:lead_one).reload.crm_stage
    assert_match "movidos para &quot;Qualificação&quot;", response.body

    delete crm_stage_path(crm_stages(:sales_6))
    assert_redirected_to crm_pipeline_path("sales")
    assert_not CrmStage.exists?(crm_stages(:sales_6).id)
  end

  # --- Funil de Vendas ---

  test "board shows the user's open deals per stage with totals" do
    sign_in_as users(:one)
    get deals_path
    assert_response :success

    assert_select "section#deal_column_#{crm_stages(:sales_1).id}" do
      assert_select "article#card_deal_#{deals(:lead_one).id}", text: /Juliana Alves/
    end
    assert_select "article#card_deal_#{deals(:broker_lead).id}", count: 0
    assert_select "dl", text: /R\$ 3.080,00/ # 2.400 + 680 em negociação
  end

  test "brokers use the sales funnel but portal clients cannot" do
    sign_in_as users(:two)
    get deals_path
    assert_response :success
    assert_select "article#card_deal_#{deals(:broker_lead).id}"
    assert_select "a[href=?]", crm_pipeline_path("sales"), count: 0

    sign_in_as users(:mariana_portal)
    get deals_path
    assert_redirected_to portal_root_path
  end

  test "creates a lead deal and a client deal, rejecting another broker's client" do
    sign_in_as users(:one)
    get new_deal_path(client_id: clients(:eduardo).id)
    assert_select "select#deal_client_id option[selected][value=?]", clients(:eduardo).id.to_s

    assert_difference("Deal.count", 1) do
      post deals_path, params: { deal: { title: "Vida empresarial", contact_name: "Paula Reis", contact_phone: "(17) 98888-0000",
                                         product_interest: "Vida em Grupo", estimated_premium: "12000.50", expected_close_on: Date.current + 15 } }
    end
    assert_redirected_to deals_path
    deal = Deal.order(:id).last
    assert_equal [ crm_stages(:sales_1), 1_200_050, users(:one) ], [ deal.crm_stage, deal.estimated_premium_cents, deal.user ]

    assert_no_difference("Deal.count") do
      post deals_path, params: { deal: { title: "Cliente alheio", client_id: clients(:other_broker_client).id } }
    end
    assert_response :unprocessable_entity

    # A stage outside the sales funnel is ignored: the deal enters the first sales stage.
    post deals_path, params: { deal: { title: "Fase errada", contact_name: "X", crm_stage_id: crm_stages(:renewals_1).id } }
    assert_equal crm_stages(:sales_1), Deal.find_by!(title: "Fase errada").crm_stage
  end

  test "edits, moves via turbo stream and deletes a deal; other users' deals are not found" do
    deal = deals(:lead_one)
    sign_in_as users(:one)

    get edit_deal_path(deal)
    assert_response :success
    patch deal_path(deal), params: { deal: { title: "Vida para o casal Alves", crm_stage_id: crm_stages(:sales_2).id } }
    assert_redirected_to deals_path
    assert_equal [ "Vida para o casal Alves", crm_stages(:sales_2) ], [ deal.reload.title, deal.crm_stage ]

    patch move_deal_path(deal), params: { stage: crm_stages(:sales_5).id }, as: :turbo_stream
    assert_response :success
    assert_match "turbo-stream action=\"replace\" target=\"sales_board\"", response.body
    assert deal.reload.crm_stage.outcome_won?
    assert_not_nil deal.closed_at

    patch move_deal_path(deal), params: { stage: crm_stages(:renewals_1).id }, as: :turbo_stream
    assert_response :unprocessable_entity

    get edit_deal_path(deals(:broker_lead))
    assert_response :not_found

    assert_difference("Deal.count", -1) { delete deal_path(deal) }
    assert_redirected_to deals_path
  end

  test "a won lead offers to register the client with the contact data prefilled" do
    deal = deals(:lead_one)
    deal.move_to!(crm_stages(:sales_5))
    sign_in_as users(:one)

    get deals_path
    link = css_select("article#card_deal_#{deal.id} a").find { |a| a.text.strip == "Cliente" }
    assert link
    get link["href"]
    assert_response :success
    assert_select "input[name=?][value=?]", "client[name]", "Juliana Alves"
    assert_select "input[name=?][value=?]", "client[phone]", "(17) 99123-4567"
  end

  # --- Backup ---

  test "backup carries deals and the renewal stage by name, and old backups map the legacy stage keys" do
    policies(:healthy_active).update!(crm_stage: crm_stages(:renewals_3))
    lead_title = deals(:lead_one).title
    json = Portability::BackupExporter.call(users(:one))
    data = JSON.parse(json)
    assert_equal 4, data["schema_version"]
    assert_includes data["deals"].map { |d| d["title"] }, "Seguro do apartamento"

    Portability::BackupImporter.call(users(:one), json, replace_existing: true)
    assert_equal 2, users(:one).deals.count
    quote = users(:one).deals.find_by!(title: "Seguro do apartamento")
    assert_equal [ "Mariana Costa", crm_stages(:sales_3) ], [ quote.client.name, quote.crm_stage ]
    assert_equal crm_stages(:renewals_3), users(:one).policies.find_by!(policy_number: policies(:healthy_active).policy_number).crm_stage

    # Agenda tasks come back with their client, policy and lead.
    tasks = users(:one).tasks.index_by(&:title)
    assert_equal 3, tasks.size
    review = tasks.fetch("Revisão da carteira da Mariana")
    assert_equal [ "Mariana Costa", "ZRX-1001", "10:00", 60, "high" ],
      [ review.client.name, review.policy.policy_number, review.start_time.strftime("%H:%M"), review.estimate_minutes, review.priority ]
    assert_equal lead_title, tasks.fetch("Ligar para a Juliana").deal.title
    assert tasks.fetch("Conferir comissões").completed?

    legacy = data.merge("schema_version" => 2, "deals" => nil, "tasks" => nil)
    legacy["clients"].first["activities"] = [ { "title" => "Follow-up antigo", "kind" => "whatsapp", "due_on" => nil, "status" => "completed" } ]
    legacy["clients"].each { |c| c["policies"].each { |p| p.delete("crm_stage"); p["anniversary_stage"] = "proposal" } }
    Portability::BackupImporter.call(users(:one), legacy.to_json, replace_existing: true)
    assert_equal [ crm_stages(:renewals_4) ], users(:one).policies.map(&:crm_stage).uniq
    old = users(:one).tasks.sole
    assert_equal [ "Follow-up antigo", "whatsapp", true ], [ old.title, old.kind, old.completed? ]
    assert_equal legacy["clients"].first["name"], old.client.name
  end
end
