require "test_helper"

class PolicyTest < ActiveSupport::TestCase
  test "calculates annualized premium and estimated commission for 1st year, renewal, and override" do
    policy = policies(:healthy_active)
    # 500.00 monthly => 6,000.00/year; 1st year rate 50% => 3,000.00
    assert_equal 600_000, policy.annualized_premium_cents
    assert_equal 300_000, policy.estimated_annual_commission_cents

    policy.is_renewal = true
    # Renewal rate 5% => 300.00
    assert_equal 30_000, policy.estimated_annual_commission_cents

    policy.commission_rate_override = 12.5
    assert_equal 75_000, policy.estimated_annual_commission_cents
  end

  test "detects beneficiary consistency at 100% vs incomplete" do
    assert policies(:healthy_active).beneficiaries_consistent?
    assert_equal BigDecimal("100"), policies(:healthy_active).beneficiaries_percentage_sum

    assert_not policies(:overdue_policy).beneficiaries_consistent?
    assert_equal BigDecimal("75"), policies(:overdue_policy).beneficiaries_percentage_sum
  end

  test "detects stalled proposals at 15 days or more" do
    proposal = policies(:stalled_proposal)
    assert proposal.stalled_proposal?(Date.current)
    assert proposal.proposal_age_days(Date.current) >= 15

    fresh = Policy.new(
      user: users(:one),
      client: clients(:mariana),
      insurer: "Azos",
      product_name: "Vida Simples",
      status: "proposal",
      proposal_submitted_at: Date.current - 5.days
    )
    assert_not fresh.stalled_proposal?(Date.current)
  end

  test "validates effective_until not before effective_from" do
    policy = Policy.new(
      user: users(:one),
      client: clients(:mariana),
      insurer: "Porto Seguro",
      product_name: "Vida",
      status: "active",
      effective_from: Date.new(2026, 6, 10),
      effective_until: Date.new(2026, 5, 1)
    )
    assert_not policy.valid?
    assert policy.errors[:effective_until].any?
  end

  test "validates beneficiary, coverage, installment, and policy_note models" do
    b = Beneficiary.new(policy: policies(:healthy_active), name: "Teste", relationship: "Cônjuge", percentage: 0)
    assert_not b.valid?

    c = PolicyCoverage.new(policy: policies(:healthy_active), name: "IPA", insured_amount: "150000")
    assert c.valid?
    assert_equal 15_000_000, c.insured_amount_cents

    inst = installments(:overdue_unpaid_1)
    assert_equal "Em atraso", inst.status_label
    assert inst.days_overdue >= 12

    note = policy_notes(:mariana_initial_note)
    assert_equal "Anotação", note.kind_label
  end
end
