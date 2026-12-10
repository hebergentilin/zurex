require "test_helper"

class PortfolioServicesTest < ActiveSupport::TestCase
  test "dashboard metrics computes protected capital, annual premium, commission, and 6-month forecast" do
    metrics = Portfolio::DashboardMetrics.call(users(:one))

    assert metrics.has_policies
    # Protected policies: healthy_active (2.0M) + overdue_policy (1.0M) = 3.0M (stalled_proposal excluded from under_protection)
    assert_equal 300_000_000, metrics.protected_capital_cents
    # Annualized premium: (500 * 12) + (400 * 12) = 10,800.00 => 1,080,000 cents
    assert_equal 1_080_000, metrics.annual_premium_cents
    # 50% 1st year commission => 540,000 cents
    assert_equal 540_000, metrics.estimated_annual_commission_cents
    assert_equal 6, metrics.upcoming_premiums_6_months.size
    assert metrics.insurer_breakdown.any?
    assert metrics.status_breakdown.any?
  end

  test "radar builder collects all 7 alert types in strict urgency order" do
    # Relative to today: the installment fixtures are dated from Date.current (one is due in 4 days).
    ref_date = Date.current
    user = users(:one)

    # Ensure we also trigger expiring_policy and policy_anniversary on ref_date
    expiring_client = user.clients.create!(
      name: "Aniversariante Hoje",
      birth_date: (ref_date + 2.days).prev_year(36), # birthday in 2 days (rank 70)
      annual_income_cents: 10_000_000
    )
    anniv_policy = user.policies.create!(
      client: expiring_client,
      insurer: "SulAmérica",
      product_name: "Vida",
      status: "active",
      effective_from: ref_date - 1.year + 9.days, # anniversary in 9 days (rank 60)
      effective_until: ref_date + 9.days, # expiring in 9 days (rank 20)
      coverage_amount_cents: 100_000_000,
      installment_amount_cents: 30_000,
      payment_frequency: "monthly"
    )
    anniv_policy.beneficiaries.create!(name: "B1", relationship: "Cônjuge", percentage: 100)

    items = Portfolio::RadarBuilder.call(user, reference_date: ref_date)
    categories = items.map(&:category).uniq

    assert_includes categories, "overdue_installment"
    assert_includes categories, "expiring_policy"
    assert_includes categories, "upcoming_installment"
    assert_includes categories, "stalled_proposal"
    assert_includes categories, "invalid_beneficiaries"
    assert_includes categories, "policy_anniversary"
    assert_includes categories, "client_birthday"

    # Verify strict priority_rank non-decreasing order
    ranks = items.map(&:priority_rank)
    assert_equal ranks.sort, ranks

    # Verify category filter
    only_bday = Portfolio::RadarBuilder.call(user, reference_date: ref_date, category: "client_birthday")
    assert only_bday.all? { |i| i.category == "client_birthday" }
  end

  test "protection gap analyzer ranks clients by largest uncovered gap and supports custom multiple" do
    # Mariana: income 200k * 10 = 2.0M, active coverage = 2.0M => gap 0
    # Eduardo: income 350k * 10 = 3.5M, overdue (under protection) coverage = 1.0M => gap 2.5M
    summary = Portfolio::ProtectionGapAnalyzer.call(users(:one))

    assert_equal 10, summary.multiple.to_i
    assert_equal clients(:eduardo), summary.items.first.client
    assert_equal 250_000_000, summary.items.first.gap_cents
    assert_equal 0, summary.items.second.gap_cents

    # Simulate 15x multiple -> Mariana now has gap of 1.0M (3.0M - 2.0M)
    summary_15x = Portfolio::ProtectionGapAnalyzer.call(users(:one), multiple: 15)
    mariana_item = summary_15x.items.find { |i| i.client == clients(:mariana) }
    assert_equal 100_000_000, mariana_item.gap_cents
  end
end
