require "test_helper"

class DashboardAndRadarControllerTest < ActionDispatch::IntegrationTest
  test "redirects unauthenticated user to login" do
    get root_path
    assert_redirected_to new_session_path
  end

  test "renders dashboard with KPIs, charts, brand logo, and sync badge" do
    sign_in_as users(:one)
    get root_path
    assert_response :success
    assert_select "span", /Espaço privado sincronizado/
    assert_select "p", /Capital sob Proteção/
    assert_select "h2", /Prêmios Previstos/
    assert_select "h2", /Status da Carteira/
    assert_select "h2", /Participação por Seguradora/
  end

  test "renders radar with prioritized items and category filter" do
    sign_in_as users(:one)
    get radar_path
    assert_response :success
    assert_select "h1", /Radar de Ações/
    assert_match "Eduardo Almeida", response.body

    get radar_path(category: "stalled_proposal")
    assert_response :success
    assert_match "Proposta parada", response.body
  end

  test "renders protection gap page and simulates custom multiple" do
    sign_in_as users(:one)
    get protection_gap_path
    assert_response :success
    assert_select "h1", /Lacuna de Proteção/
    assert_match "Eduardo Almeida", response.body

    get protection_gap_path(multiple: 15)
    assert_response :success
    assert_match "Proteção Ideal (15×)", response.body
  end

  test "previews whatsapp message modal and logs sent contact via turbo_stream and html" do
    sign_in_as users(:one)
    policy = policies(:overdue_policy)

    get preview_whatsapp_message_path(
      client_id: policy.client_id,
      policy_id: policy.id,
      template: "friendly_billing"
    )
    assert_response :success
    assert_match "wa.me/5517992223344", response.body

    assert_difference("policy.policy_notes.count", 1) do
      post log_sent_whatsapp_message_path(policy_id: policy.id, template: "friendly_billing"), as: :turbo_stream
    end
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type

    assert_difference("policy.policy_notes.count", 1) do
      post log_sent_whatsapp_message_path(policy_id: policy.id, template: "renewal")
    end
    assert_redirected_to policy_path(policy)
  end
end
