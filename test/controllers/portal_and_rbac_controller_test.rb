require "test_helper"

class PortalAndRbacControllerTest < ActionDispatch::IntegrationTest
  test "portal client views only shared policies in dedicated portal layout without internal broker data" do
    # Create an unshared policy for Mariana to verify it stays hidden
    unshared = users(:one).policies.create!(
      client: clients(:mariana),
      insurer: "Icatu",
      product_name: "Apólice Privada Interna",
      status: "active",
      effective_from: Date.current - 10.days,
      coverage_amount_cents: 50_000_000,
      installment_amount_cents: 25_000,
      payment_frequency: "monthly",
      shared_with_client: false
    )

    sign_in_as users(:mariana_portal)

    get portal_root_path
    assert_response :success
    assert_select "span", /Portal do Cliente/
    assert_match "Vida Inteira", response.body
    assert_no_match "Apólice Privada Interna", response.body
    assert_no_match "Comissão", response.body

    shared = policies(:healthy_active)
    get portal_policy_path(shared)
    assert_response :success
    assert_match "Morte Qualquer Causa", response.body
    assert_no_match "Apólice revisada com a cliente", response.body # internal note hidden

    # Unshared policy of same client returns 404
    get portal_policy_path(unshared)
    assert_response :not_found

    # Other client's policy returns 404
    get portal_policy_path(policies(:other_broker_policy))
    assert_response :not_found
  end

  test "portal client is blocked from staff controllers and redirected to portal" do
    sign_in_as users(:mariana_portal)

    [ root_path, clients_path, policies_path, anniversary_kanban_path, radar_path, settings_path ].each do |staff_path|
      get staff_path
      assert_redirected_to portal_root_path
    end
  end

  test "active session is immediately invalidated when user becomes inactive or past deactivates_on" do
    portal_user = users(:mariana_portal)
    sign_in_as portal_user

    portal_user.update!(deactivates_on: Date.current)
    get portal_root_path
    assert_redirected_to new_session_path
  end

  test "admin manages team users while non-admin broker is forbidden" do
    # Broker cannot create team users
    sign_in_as users(:two)
    assert_no_difference("User.count") do
      post admin_users_path, params: {
        user: { name: "Novo", email_address: "novo.corretor@zurex.com.br", password: "password123", role_key: "broker" }
      }
    end
    assert_redirected_to root_path

    # Admin can view RBAC section and create/update users
    sign_in_as users(:one)
    get settings_path
    assert_response :success
    assert_match "Administração RBAC", response.body

    assert_difference("User.count", 1) do
      post admin_users_path, params: {
        user: { name: "Lucas Corretor", email_address: "lucas@zurex.com.br", password: "password123", role_key: "broker" }
      }
    end
    assert_redirected_to settings_path

    # Admin cannot self-deactivate
    patch admin_user_path(users(:one)), params: { user: { active: "0" } }
    assert_redirected_to settings_path
    assert users(:one).reload.active?

    # Admin can set deactivates_on for another user
    patch admin_user_path(users(:two)), params: { user: { active: "1", deactivates_on: (Date.current + 30.days).iso8601 } }
    assert_redirected_to settings_path
    assert_equal Date.current + 30.days, users(:two).reload.deactivates_on
  end

  test "broker toggles policy shared_with_client flag via turbo_stream and html" do
    sign_in_as users(:one)
    policy = policies(:overdue_policy)
    policy.update!(shared_with_client: false)

    patch toggle_shared_policy_path(policy), as: :turbo_stream
    assert_response :success
    assert policy.reload.shared_with_client?

    patch toggle_shared_policy_path(policy)
    assert_redirected_to policy_path(policy)
    assert_not policy.reload.shared_with_client?
  end
end
