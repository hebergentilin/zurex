require "test_helper"

class NavigationAndListingViewsTest < ActionDispatch::IntegrationTest
  test "admin sidebar shows every section and marks the current page" do
    sign_in_as users(:one)
    get policies_path
    assert_response :success

    within_sidebar do
      %w[Painel\ Executivo Radar\ de\ Ações Agenda Clientes\ &\ Follow-ups Apólices Funil\ de\ Vendas Kanban\ Aniversários
         Fases\ do\ CRM Lacuna\ de\ Proteção Usuários Configurações].each do |label|
        assert_select "a[title=?]", label
      end
      assert_select "a[aria-current=page][title=?]", "Apólices"
      assert_select "a[aria-current=page]", count: 1
    end
  end

  test "broker sidebar has settings but no user management since brokers cannot manage users" do
    sign_in_as users(:two)
    get policies_path
    assert_response :success

    within_sidebar do
      assert_select "a[title=?]", "Configurações"
      assert_select "a[title=?]", "Funil de Vendas"
      assert_select "a[title=?]", "Usuários", count: 0
      assert_select "a[title=?]", "Fases do CRM", count: 0
    end
  end

  test "signed-in user card in the sidebar links to Meu perfil and is marked current there" do
    sign_in_as users(:two)
    get policies_path
    assert_select "aside#app_sidebar a#sidebar_profile_link[href=?]", profile_path, text: /Camila Rocha/
    assert_select "aside#app_sidebar a#sidebar_profile_link[aria-current]", count: 0

    get profile_path
    assert_select "aside#app_sidebar a#sidebar_profile_link[aria-current=page]"
    assert_select "aside#app_sidebar a[aria-current=page]", count: 1
  end

  test "sidebar hides sections whose permission the role lacks and drops empty groups" do
    broker_role = roles(:broker)
    broker_role.permissions = broker_role.permissions.where.not(key: %w[kanban.manage protection_gaps.view settings.manage])

    sign_in_as users(:two)
    get policies_path
    assert_response :success

    within_sidebar do
      assert_select "a[title=?]", "Kanban Aniversários", count: 0
      assert_select "a[title=?]", "Lacuna de Proteção", count: 0
      assert_select "a[title=?]", "Apólices"
      assert_select "p", text: /Estratégia & Sistema/, count: 0
    end
  end

  test "policies listing defaults to cards, switches to a table and remembers the choice" do
    sign_in_as users(:one)

    get policies_path
    assert_select "turbo-frame#policies_list article[id^=card_policy_]"
    assert_select "turbo-frame#policies_list table", count: 0
    assert_select "a[aria-pressed=true]", text: /Cards/

    get policies_path(view: "list")
    assert_select "turbo-frame#policies_list table tr[id^=row_policy_]"
    assert_select "turbo-frame#policies_list article", count: 0
    assert_select "a[aria-pressed=true]", text: /Lista/
    assert_equal "list", cookies[:policies_view]

    get policies_path
    assert_select "turbo-frame#policies_list table"

    get policies_path(view: "bogus")
    assert_select "turbo-frame#policies_list table"
  end

  test "view toggle keeps the active filters and targets the list frame" do
    sign_in_as users(:one)

    get policies_path(q: "Prudential", status: "active")
    assert_select "a[data-turbo-frame=policies_list][href*='view=list'][href*='q=Prudential'][href*='status=active']"
    assert_match "Mariana Costa", response.body
  end

  test "clients listing switches between cards and table independently of policies" do
    sign_in_as users(:one)

    get clients_path(view: "list")
    assert_response :success
    assert_select "turbo-frame#clients_list table tr[id^=row_client_]"
    assert_match "Eduardo Almeida", response.body

    get clients_path
    assert_select "turbo-frame#clients_list table"

    get policies_path
    assert_select "turbo-frame#policies_list article[id^=card_policy_]"

    get clients_path(view: "cards")
    assert_select "turbo-frame#clients_list article[id^=card_client_]"
    assert_select "turbo-frame#clients_list table", count: 0
  end

  private

  def within_sidebar(&block)
    assert_select "aside#app_sidebar nav", &block
  end
end
