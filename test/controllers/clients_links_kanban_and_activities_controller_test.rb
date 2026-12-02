require "test_helper"

class ClientsLinksKanbanAndActivitiesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @broker = users(:one)
    sign_in_as @broker
  end

  test "broker performs manual CRUD on clients and enforces portfolio isolation" do
    get clients_path(q: "Mariana")
    assert_response :success
    assert_match "Mariana Costa", response.body
    assert_no_match "Cliente Isolado", response.body

    get new_client_path
    assert_response :success

    assert_difference("Client.count", 1) do
      post clients_path, params: {
        client: {
          name: "Dr. Henrique Prado",
          document_number: "444.555.666-77",
          phone: "(11) 98111-2233",
          email: "henrique@exemplo.com",
          annual_income: "420000"
        }
      }
    end
    created = Client.order(:id).last
    assert_redirected_to client_path(created)

    get edit_client_path(created)
    assert_response :success

    patch client_path(created), params: { client: { notes: "Médico cardiologista" } }
    assert_redirected_to client_path(created)
    assert_equal "Médico cardiologista", created.reload.notes

    assert_difference("Client.count", -1) do
      delete client_path(created)
    end
    assert_redirected_to clients_path

    # Isolation check
    get client_path(clients(:other_broker_client))
    assert_response :not_found
  end

  test "broker grants, updates, and revokes manual portal access for a client" do
    eduardo = clients(:eduardo)
    assert_nil eduardo.portal_user

    assert_difference("User.count", 1) do
      post client_portal_access_path(eduardo), params: {
        portal_access: {
          email_address: "eduardo.portal@exemplo.com",
          password: "secret123",
          active: "1",
          deactivates_on: (Date.current + 90.days).iso8601
        }
      }
    end
    assert_redirected_to client_path(eduardo)
    assert eduardo.reload.portal_access_active?

    patch client_portal_access_path(eduardo), params: {
      portal_access: {
        email_address: "eduardo.portal@exemplo.com",
        active: "0",
        deactivates_on: (Date.current + 90.days).iso8601
      }
    }
    assert_redirected_to client_path(eduardo)
    assert_not eduardo.reload.portal_access_active?

    assert_difference("User.count", -1) do
      delete client_portal_access_path(eduardo)
    end
    assert_redirected_to client_path(eduardo)
  end

  test "public shareable links allow both self-signup and individual client invite onboarding" do
    # 1. Broker creates a general self-signup link
    assert_difference("ClientRegistrationLink.count", 1) do
      post client_registration_links_path, params: {
        client_registration_link: {
          label: "Link Geral Zurex",
          expires_in_days: 15,
          portal_access_deactivates_on: (Date.current + 120.days).iso8601
        }
      }
    end
    self_link = ClientRegistrationLink.order(:id).last
    assert self_link.self_signup?

    # 2. Broker creates an individual invite link for Eduardo
    eduardo = clients(:eduardo)
    post client_registration_links_path, params: {
      client_registration_link: {
        client_id: eduardo.id,
        expires_in_days: 7
      }
    }
    invite_link = ClientRegistrationLink.order(:id).last
    assert invite_link.individual_invite?

    sign_out

    # 3. New client completes self-signup via shareable link
    get public_client_onboarding_path(self_link.token)
    assert_response :success

    assert_difference([ "Client.count", "User.count" ], 1) do
      post public_client_onboarding_path(self_link.token), params: {
        client: {
          name: "Fernanda Autoatendimento",
          document_number: "777.888.999-00",
          phone: "(11) 97777-1111",
          annual_income: "200000"
        },
        portal_user: {
          email_address: "fernanda.auto@exemplo.com",
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end
    assert_redirected_to portal_root_path

    sign_out

    # 4. Existing client Eduardo activates access via individual invite link
    get public_client_onboarding_path(invite_link.token)
    assert_response :success

    assert_no_difference("Client.count") do
      assert_difference("User.count", 1) do
        post public_client_onboarding_path(invite_link.token), params: {
          client: { name: "Eduardo AlmeidaConfirmado", phone: "(17) 99222-3344" },
          portal_user: {
            email_address: "eduardo.novo@exemplo.com",
            password: "password123",
            password_confirmation: "password123"
          }
        }
      end
    end
    assert_redirected_to portal_root_path

    # Single-use individual invite is now exhausted (410 Gone)
    sign_out
    get public_client_onboarding_path(invite_link.token)
    assert_response :gone
  end

  test "broker manages client follow-up activities via turbo_stream" do
    client = clients(:mariana)

    assert_difference("client.activities.count", 1) do
      post client_activities_path(client), params: {
        client_activity: {
          title: "Apresentar proposta de majoração",
          kind: "meeting",
          due_on: (Date.current + 2.days).iso8601,
          notes: "Reunião online às 15h"
        }
      }, as: :turbo_stream
    end
    assert_response :success

    act = client.activities.order(:id).last
    patch toggle_status_client_activity_path(client, act), as: :turbo_stream
    assert_response :success
    assert act.reload.completed?

    assert_difference("client.activities.count", -1) do
      delete client_activity_path(client, act), as: :turbo_stream
    end
    assert_response :success
  end

  test "broker views anniversary kanban and moves policy across stages via turbo_stream" do
    policy = policies(:healthy_active)
    policy.update!(effective_from: Date.current - 1.year + 25.days, anniversary_stage: "upcoming")

    get anniversary_kanban_path(window: "60")
    assert_response :success
    assert_select "h1", /Kanban de Aniversários/
    assert_match "Mariana Costa", response.body

    patch move_policy_anniversary_kanban_path(policy_id: policy.id),
      params: { stage: "contacted", window: "60" },
      as: :turbo_stream
    assert_response :success
    assert_equal "contacted", policy.reload.anniversary_stage

    patch move_policy_anniversary_kanban_path(policy_id: policy.id),
      params: { stage: "invalid_stage" },
      as: :turbo_stream
    assert_response :unprocessable_entity
  end
end
