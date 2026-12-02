require "test_helper"

class RbacAndPhase2ModelsTest < ActiveSupport::TestCase
  test "rbac synchronizer populates roles and permissions and supports dynamic custom roles" do
    Rbac::Synchronizer.call!

    admin = users(:one)
    broker = users(:two)
    portal_user = users(:mariana_portal)

    assert admin.admin?
    assert admin.can?("users.manage")
    assert admin.can?("policies.share")

    assert broker.broker?
    assert broker.can?("clients.manage")
    assert_not broker.can?("users.manage")

    assert portal_user.portal_client?
    assert portal_user.can?("portal.view_shared_policies")
    assert_not portal_user.can?("dashboard.view")

    # Verify readiness for dynamic roles in DB
    auditor_role = Role.create!(key: "auditor", name: "Auditor Externo", system_role: false)
    auditor_role.permissions << Permission.find_by!(key: "dashboard.view")
    auditor = User.create!(
      name: "Auditor",
      email_address: "auditor@zurex.com.br",
      password: "password",
      role: auditor_role
    )
    assert auditor.can?("dashboard.view")
    assert_not auditor.can?("policies.manage")
  end

  test "enforces 1 portal login per PF client and evaluates active and deactivates_on flags" do
    duplicate = User.new(
      name: "Mariana Duplicada",
      email_address: "mariana2@zurex.com.br",
      password: "password",
      role: roles(:client),
      client_profile: clients(:mariana)
    )
    assert_not duplicate.valid?
    assert duplicate.errors[:client_id].any?

    pu = users(:mariana_portal)
    assert pu.access_currently_valid?(Date.current)
    assert_includes pu.access_status_label(Date.current), "Ativo até"

    # On or after deactivates_on, access is automatically invalid and permissions return false
    future_expired = pu.deactivates_on
    travel_to future_expired do
      assert_not pu.access_currently_valid?
      assert_not pu.can?("portal.view_shared_policies")
    end
  end

  test "deactivate expired access job disables users and revokes active sessions" do
    pu = users(:mariana_portal)
    pu.sessions.create!
    pu.update!(deactivates_on: Date.current)

    Users::DeactivateExpiredAccessJob.perform_now(Date.current)

    assert_not pu.reload.active?
    assert_equal 0, pu.sessions.count
  end

  test "registration link tracks usability, expiration, and max_uses" do
    link = users(:one).client_registration_links.create!(
      client: clients(:eduardo),
      kind: "individual_invite",
      expires_at: 5.days.from_now
    )
    assert link.usable?
    assert_equal 1, link.max_uses

    link.register_usage!
    assert_equal 1, link.uses_count
    assert_not link.usable?
    assert_equal "Revogado", link.status_label
  end

  test "client activity tracks overdue, due_today, and completion toggle" do
    act = clients(:mariana).activities.create!(
      user: users(:one),
      title: "Enviar comparativo",
      kind: "whatsapp",
      due_on: Date.current - 1.day
    )
    assert act.overdue?
    assert_equal "WhatsApp", act.kind_label

    act.toggle_completion!
    assert act.completed?
    assert_not act.overdue?

    act.toggle_completion!
    assert act.pending?
  end

  test "anniversary kanban builder groups policies and resets completed stage on new cycle year" do
    policy = policies(:healthy_active)
    policy.update!(
      effective_from: Date.current - 1.year + 20.days,
      anniversary_stage: "completed",
      anniversary_target_year: Date.current.year - 1
    )

    board = Portfolio::AnniversaryKanbanBuilder.call(users(:one), window: "30")
    assert_operator board.total_cards, :>=, 1
    # Previous year's completed card resets to upcoming for the new anniversary year
    assert_equal "upcoming", policy.reload.anniversary_stage
  end
end
