require "test_helper"

class PoliciesAndTrackingControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as @user
  end

  test "lists policies with search, status, and insurer filters and hides other broker policies" do
    get policies_path
    assert_response :success
    assert_match "Mariana Costa", response.body
    assert_no_match "Cliente Isolado", response.body

    get policies_path(q: "Prudential", status: "active", insurer: "Prudential")
    assert_response :success
    assert_match "Mariana Costa", response.body
    assert_no_match "Horizonte Vida", response.body
  end

  test "enforces strict multi-broker isolation on show, edit, update, and destroy" do
    foreign_policy = policies(:other_broker_policy)

    get policy_path(foreign_policy)
    assert_response :not_found

    get edit_policy_path(foreign_policy)
    assert_response :not_found

    patch policy_path(foreign_policy), params: { policy: { product_name: "Hack" } }
    assert_response :not_found

    delete policy_path(foreign_policy)
    assert_response :not_found
  end

  test "creates policy with inline client, beneficiaries != 100%, coverages, and generates installments" do
    get new_policy_path
    assert_response :success

    assert_difference([ "Policy.count", "Client.count" ], 1) do
      post policies_path, params: {
        policy: {
          policy_number: "ZRX-NEW-01",
          insurer: "Azos",
          product_name: "Vida Sob Medida",
          status: "active",
          effective_from: Date.current.iso8601,
          effective_until: (Date.current + 1.year).iso8601,
          coverage_amount: "800000.00",
          installment_amount: "220.00",
          payment_frequency: "monthly",
          client_attributes: {
            name: "Beatriz Nogueira",
            document_number: "555.666.777-88",
            birth_date: "1991-07-15",
            phone: "(11) 97777-6666",
            annual_income: "150000.00"
          },
          beneficiaries_attributes: {
            "0" => { name: "Paulo Nogueira", relationship: "Cônjuge", percentage: "80" }
          },
          coverages_attributes: {
            "0" => { name: "Morte Qualquer Causa", insured_amount: "800000.00" }
          }
        }
      }
    end

    created = Policy.order(:id).last
    assert_redirected_to policy_path(created)
    assert_equal 12, created.installments.count
    assert_not created.beneficiaries_consistent?

    follow_redirect!
    assert_response :success
    assert_match "soma dos beneficiários não fecha 100%", response.body
  end

  test "creates policy linked to existing client and handles invalid submission" do
    existing = clients(:mariana)
    assert_no_difference("Client.count") do
      assert_difference("Policy.count", 1) do
        post policies_path, params: {
          existing_client_id: existing.id,
          policy: {
            insurer: "Omint",
            product_name: "Vida Vital",
            status: "active",
            effective_from: Date.current.iso8601,
            coverage_amount: "500000",
            installment_amount: "300",
            payment_frequency: "quarterly",
            client_attributes: { name: existing.name }
          }
        }
      end
    end

    assert_no_difference("Policy.count") do
      post policies_path, params: {
        policy: {
          insurer: "",
          product_name: "",
          status: "active",
          client_attributes: { name: "" }
        }
      }
    end
    assert_response :unprocessable_entity
  end

  test "edits, updates, and destroys policy" do
    policy = policies(:healthy_active)
    get edit_policy_path(policy)
    assert_response :success

    patch policy_path(policy), params: {
      policy: {
        product_name: "Vida Inteira Plus",
        coverage_amount: "2500000.00"
      }
    }
    assert_redirected_to policy_path(policy)
    assert_equal "Vida Inteira Plus", policy.reload.product_name

    assert_difference("Policy.count", -1) do
      delete policy_path(policy)
    end
    assert_redirected_to policies_path
  end

  test "toggles installment payment via turbo_stream and synchronizes policy status and health score" do
    policy = policies(:overdue_policy)
    inst = installments(:overdue_unpaid_1)
    assert policy.overdue?

    patch toggle_paid_policy_installment_path(policy, inst), as: :turbo_stream
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert inst.reload.paid?
    assert policy.reload.active?
    assert_operator policy.health_score, :>, 40

    # Toggle back to unpaid via HTML fallback
    patch toggle_paid_policy_installment_path(policy, inst)
    assert_redirected_to policy_path(policy)
    assert inst.reload.overdue?
    assert policy.reload.overdue?
  end

  test "creates and destroys policy notes via turbo_stream" do
    policy = policies(:healthy_active)

    assert_difference("policy.policy_notes.count", 1) do
      post policy_policy_notes_path(policy), params: { policy_note: { body: "Ligação realizada com sucesso." } }, as: :turbo_stream
    end
    assert_response :success

    note = policy.policy_notes.manual.first
    assert_difference("policy.policy_notes.count", -1) do
      delete policy_policy_note_path(policy, note), as: :turbo_stream
    end
    assert_response :success
  end
end
