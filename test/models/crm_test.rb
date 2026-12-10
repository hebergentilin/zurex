require "test_helper"

class CrmTest < ActiveSupport::TestCase
  # --- CrmPipeline ---

  test "default funnels are created once and later runs keep the team's edits" do
    Task.delete_all
    Deal.delete_all
    Policy.update_all(crm_stage_id: nil)
    CrmStage.delete_all
    CrmPipeline.delete_all

    CrmPipeline.ensure_defaults!
    assert_equal [ "Próximos Aniversários", "Em Análise", "Contato Feito", "Revisão / Proposta", "Concluído" ], CrmPipeline.renewals.stages.map(&:name)
    assert_equal %w[Lead Qualificação Cotação Proposta\ enviada Ganho Perdido], CrmPipeline.sales.stages.map(&:name)

    CrmPipeline.sales.stages.first.update!(name: "Contato inicial")
    assert_no_difference("CrmStage.count") { CrmPipeline.ensure_defaults! }
    assert_equal "Contato inicial", CrmPipeline.sales.first_stage.name
  end

  test "fetch! recreates a missing funnel" do
    Task.delete_all
    Deal.delete_all
    crm_pipelines(:sales).destroy!
    assert_equal 6, CrmPipeline.sales.stages.count
  end

  # --- CrmStage ---

  test "stage needs a #RRGGBB color and a name unique within its funnel" do
    stage = crm_pipelines(:sales).stages.build(name: "Lead", color: "vermelho")
    assert_not stage.valid?
    assert stage.errors.of_kind?(:name, :taken)
    assert stage.errors.added?(:color, :invalid, value: "VERMELHO")

    stage.name = "Em negociação"
    stage.color = " #f26b35 "
    assert stage.valid?
    assert_equal "#F26B35", stage.color

    # Same name is fine in the other funnel.
    assert crm_pipelines(:renewals).stages.build(name: "Lead", color: "#000000").valid?
  end

  test "new stages go to the end and a funnel has at most twelve" do
    stage = crm_pipelines(:sales).stages.create!(name: "Documentação", color: "#14B8A6")
    assert_equal 7, stage.position

    5.times { |i| crm_pipelines(:sales).stages.create!(name: "Extra #{i}", color: "#000000") }
    over = crm_pipelines(:sales).stages.build(name: "Demais", color: "#000000")
    assert_not over.save
    assert_match "no máximo 12", over.errors.full_messages.to_sentence
  end

  test "move_to! reorders the funnel keeping positions contiguous" do
    crm_stages(:sales_5).move_to!(1)
    assert_equal %w[Ganho Lead Qualificação Cotação Proposta\ enviada Perdido], crm_pipelines(:sales).stages.reload.map(&:name)
    assert_equal (1..6).to_a, crm_pipelines(:sales).stages.map(&:position)

    crm_stages(:sales_5).move_to!(99)
    assert_equal "Ganho", crm_pipelines(:sales).stages.reload.last.name
  end

  test "removing a stage with cards needs a target in the same funnel and moves policies and deals" do
    stage = crm_stages(:renewals_2)
    policy = policies(:healthy_active)
    policy.update!(crm_stage: stage)

    assert_not stage.destroy_moving_cards_to!(nil)
    assert_not stage.destroy_moving_cards_to!(crm_stages(:sales_1))
    assert CrmStage.exists?(stage.id)

    assert stage.destroy_moving_cards_to!(crm_stages(:renewals_4))
    assert_equal crm_stages(:renewals_4), policy.reload.crm_stage
    assert_equal (1..4).to_a, crm_pipelines(:renewals).stages.reload.map(&:position)
  end

  test "deals moved into a won stage by a stage removal are closed" do
    deal = deals(:lead_one)
    assert_nil deal.closed_at
    assert crm_stages(:sales_1).destroy_moving_cards_to!(crm_stages(:sales_5))
    assert_equal crm_stages(:sales_5), deal.reload.crm_stage
    assert_not_nil deal.closed_at
  end

  test "an empty stage can be removed without a target but never the last one" do
    stage = crm_stages(:renewals_5)
    assert stage.destroy_moving_cards_to!(nil)

    pipeline = crm_pipelines(:renewals)
    pipeline.stages.reload.drop(1).each { |s| s.destroy_moving_cards_to!(pipeline.stages.first) }
    last = pipeline.stages.reload.sole
    assert_not last.destroy_moving_cards_to!(nil)
    assert_match "pelo menos uma fase", last.errors.full_messages.to_sentence
  end

  test "changing a stage's outcome closes or reopens its deals" do
    deal = deals(:client_quote)
    crm_stages(:sales_3).update!(outcome: "lost")
    assert_not_nil deal.reload.closed_at

    crm_stages(:sales_3).update!(outcome: "open")
    assert_nil deal.reload.closed_at
  end

  # --- Deal ---

  test "deal needs a client or a contact name and starts in the first sales stage" do
    deal = users(:one).deals.build(title: "Sem ninguém")
    assert_not deal.valid?
    assert deal.errors.key?(:contact_name)

    deal.contact_name = "Contato novo"
    deal.save!
    assert_equal crm_stages(:sales_1), deal.crm_stage
    assert deal.lead?
    assert_equal "Contato novo", deal.display_name
  end

  test "deal client must belong to the owner and its stage to the sales funnel" do
    deal = users(:one).deals.build(title: "X", client: clients(:other_broker_client), crm_stage: crm_stages(:renewals_1))
    assert_not deal.valid?
    assert deal.errors.key?(:client)
    assert deal.errors.key?(:crm_stage)
  end

  test "closing time is set on won or lost stages, cleared when reopened, and old closed deals leave the board" do
    deal = deals(:lead_one)
    deal.move_to!(crm_stages(:sales_5))
    closed_at = deal.closed_at
    assert_not_nil closed_at

    deal.move_to!(crm_stages(:sales_6))
    assert_equal closed_at, deal.reload.closed_at

    deal.move_to!(crm_stages(:sales_2))
    assert_nil deal.closed_at

    deal.move_to!(crm_stages(:sales_5))
    deal.update_column(:closed_at, 31.days.ago)
    assert_not_includes users(:one).deals.on_board, deal
    assert_includes users(:one).deals.on_board, deals(:client_quote)
  end

  test "destroying a client turns its deals back into leads under the client's name" do
    client = clients(:mariana)
    deal = deals(:client_quote)
    client.destroy!

    deal.reload
    assert_nil deal.client_id
    assert_equal client.name, deal.contact_name
    assert deal.valid?
  end

  test "policy stage must be a renewals stage, and no stage means the first one" do
    policy = policies(:healthy_active)
    policy.crm_stage = crm_stages(:sales_1)
    assert_not policy.valid?
    assert policy.errors.key?(:crm_stage)

    policy.crm_stage = nil
    assert_equal crm_stages(:renewals_1), policy.renewal_stage
    assert_equal "Próximos Aniversários", policy.anniversary_stage_label
  end
end
