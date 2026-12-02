require "test_helper"

class InstallmentServicesTest < ActiveSupport::TestCase
  test "generates 12 monthly installments, 4 quarterly, 2 semiannual, and 1 annual" do
    client = clients(:mariana)
    start_date = Date.new(2026, 1, 15)

    { "monthly" => 12, "quarterly" => 4, "semiannual" => 2, "annual" => 1 }.each do |freq, expected_count|
      policy = users(:one).policies.create!(
        client: client,
        insurer: "Prudential",
        product_name: "Plano #{freq}",
        status: "active",
        effective_from: start_date,
        effective_until: start_date + 1.year,
        coverage_amount_cents: 100_000_000,
        installment_amount_cents: 50_000,
        payment_frequency: freq
      )

      generated = Policies::InstallmentGenerator.call(policy, reference_date: start_date)
      assert_equal expected_count, generated.size, "Expected #{expected_count} installments for #{freq}"
      assert_equal start_date, generated.first.due_date
    end
  end

  test "skips installment generation for proposals and preserves paid installments on update" do
    proposal = policies(:stalled_proposal)
    assert_empty Policies::InstallmentGenerator.call(proposal)

    active = policies(:healthy_active)
    Policies::InstallmentGenerator.call(active)
    first = active.installments.find_by!(number: 1)
    assert first.paid?

    active.update!(installment_amount_cents: 75_000)
    Policies::InstallmentGenerator.call(active)
    assert_equal 50_000, first.reload.amount_cents
    assert_equal 75_000, active.installments.find_by!(number: 3).amount_cents
  end

  test "status synchronizer transitions active policy to overdue and back to active when paid" do
    policy = users(:one).policies.create!(
      client: clients(:mariana),
      insurer: "Omint",
      product_name: "Vida Premium",
      status: "active",
      effective_from: Date.current - 20.days,
      effective_until: Date.current + 345.days,
      coverage_amount_cents: 200_000_000,
      installment_amount_cents: 80_000,
      payment_frequency: "monthly"
    )
    policy.beneficiaries.create!(name: "Beneficiário 1", relationship: "Cônjuge", percentage: 100)
    policy.coverages.create!(name: "Morte Qualquer Causa", insured_amount_cents: 200_000_000)

    Policies::InstallmentGenerator.call(policy)
    assert policy.reload.overdue?, "Policy with past unpaid installment must automatically become overdue"
    assert policy.policy_notes.status_change.exists?

    policy.installments.overdue.find_each do |inst|
      inst.update!(status: "paid", paid_on: Date.current)
    end
    Policies::StatusSynchronizer.call(policy)

    assert policy.reload.active?, "Policy must return to active once overdue installments are paid"
    assert_equal 100, policy.health_score
  end

  test "status synchronizer marks policy expired when effective_until is in the past and no overdue installments" do
    policy = users(:one).policies.create!(
      client: clients(:mariana),
      insurer: "MetLife",
      product_name: "Anual",
      status: "active",
      effective_from: Date.current - 400.days,
      effective_until: Date.current - 35.days,
      coverage_amount_cents: 200_000_000,
      installment_amount_cents: 120_000,
      payment_frequency: "annual"
    )
    Policies::InstallmentGenerator.call(policy)
    policy.installments.update_all(status: "paid", paid_on: Date.current - 400.days)

    Policies::StatusSynchronizer.call(policy)
    assert policy.reload.expired?
  end
end
