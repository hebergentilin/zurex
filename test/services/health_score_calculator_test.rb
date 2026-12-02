require "test_helper"

class HealthScoreCalculatorTest < ActiveSupport::TestCase
  test "awards 100 points to complete, up-to-date policy with 100% beneficiaries and adequate coverage" do
    result = Policies::HealthScoreCalculator.call(policies(:healthy_active))
    assert_equal 100, result.score
    assert_equal "Excelente", result.grade
  end

  test "returns 0 for cancelled policy" do
    policy = policies(:healthy_active)
    policy.status = "cancelled"
    result = Policies::HealthScoreCalculator.call(policy)
    assert_equal 0, result.score
    assert_equal "Cancelada", result.grade
  end

  test "deducts points for overdue installments, beneficiary mismatch, missing coverages, and protection gap" do
    # overdue_policy has:
    # - 1 overdue installment (-35)
    # - beneficiaries at 75% (-20)
    # - 1 coverage (0)
    # - active term (0)
    # - client income 350k * 10 = 3.5M; coverage 1.0M (< 50% of 3.5M => -5)
    # Expected: 100 - 35 - 20 - 5 = 40
    result = Policies::HealthScoreCalculator.call(policies(:overdue_policy))
    assert_equal 40, result.score
    assert_equal "Atenção", result.grade
  end

  test "deducts points for stalled proposal, no beneficiaries, and no coverages" do
    # stalled_proposal has:
    # - stalled >= 15 days (-25)
    # - no beneficiaries (-20)
    # - no coverages (-10)
    # - client income 350k * 10 = 3.5M, coverage 1.5M (< 50% => -5)
    # Expected: 100 - 25 - 20 - 10 - 5 = 40
    result = Policies::HealthScoreCalculator.call(policies(:stalled_proposal))
    assert_equal 40, result.score
  end
end
