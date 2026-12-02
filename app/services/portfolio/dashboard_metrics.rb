module Portfolio
  class DashboardMetrics
    MonthlyBucket = Data.define(:month_date, :label, :total_cents, :paid_cents, :open_cents)
    StatusSlice = Data.define(:status, :label, :count, :percentage, :annual_premium_cents)
    InsurerSlice = Data.define(:insurer, :count, :capital_cents, :share_percentage)

    Summary = Data.define(
      :has_policies,
      :policies_count,
      :clients_count,
      :overdue_count,
      :proposals_count,
      :protected_capital_cents,
      :annual_premium_cents,
      :estimated_annual_commission_cents,
      :portfolio_health_score,
      :portfolio_health_grade,
      :upcoming_premiums_6_months,
      :status_breakdown,
      :insurer_breakdown
    )

    def self.call(user, reference_date: Date.current)
      new(user, reference_date: reference_date).call
    end

    def initialize(user, reference_date: Date.current)
      @user = user
      @reference_date = reference_date
    end

    def call
      policies = @user.policies.includes(:client, :installments, :beneficiaries, :coverages).to_a
      protected_policies = policies.select(&:under_protection?)
      operational_policies = policies.reject(&:cancelled?)

      protected_capital = protected_policies.sum(&:coverage_amount_cents)
      annual_premium = protected_policies.sum(&:annualized_premium_cents)
      annual_commission = protected_policies.sum(&:estimated_annual_commission_cents)

      avg_score =
        if operational_policies.any?
          (operational_policies.sum(&:health_score).to_f / operational_policies.size).round
        else
          0
        end

      Summary.new(
        has_policies: policies.any?,
        policies_count: policies.size,
        clients_count: @user.clients.count,
        overdue_count: policies.count(&:overdue?),
        proposals_count: policies.count(&:proposal?),
        protected_capital_cents: protected_capital,
        annual_premium_cents: annual_premium,
        estimated_annual_commission_cents: annual_commission,
        portfolio_health_score: avg_score,
        portfolio_health_grade: health_grade(avg_score, operational_policies.any?),
        upcoming_premiums_6_months: build_upcoming_premiums(operational_policies),
        status_breakdown: build_status_breakdown(policies),
        insurer_breakdown: build_insurer_breakdown(operational_policies)
      )
    end

    private

    def build_upcoming_premiums(operational_policies)
      start_month = @reference_date.beginning_of_month
      months = (0..5).map { |offset| start_month.advance(months: offset) }
      end_date = months.last.end_of_month

      installments = operational_policies.flat_map(&:installments).select do |inst|
        !inst.cancelled? && inst.due_date >= start_month && inst.due_date <= end_date
      end

      grouped = installments.group_by { |inst| inst.due_date.beginning_of_month }

      months.map do |month_date|
        bucket_items = grouped.fetch(month_date, [])
        paid_cents = bucket_items.select(&:paid?).sum(&:amount_cents)
        open_cents = bucket_items.reject(&:paid?).sum(&:amount_cents)
        MonthlyBucket.new(
          month_date: month_date,
          label: I18n.l(month_date, format: "%b/%y").capitalize,
          total_cents: paid_cents + open_cents,
          paid_cents: paid_cents,
          open_cents: open_cents
        )
      end
    end

    def build_status_breakdown(policies)
      total = policies.size
      Policy::STATUS_LABELS.map do |status_key, label|
        matching = policies.select { |p| p.status == status_key }
        pct = total.positive? ? ((matching.size.to_f / total) * 100).round(1) : 0.0
        StatusSlice.new(
          status: status_key,
          label: label,
          count: matching.size,
          percentage: pct,
          annual_premium_cents: matching.sum(&:annualized_premium_cents)
        )
      end.select { |slice| slice.count.positive? || policies.empty? }
    end

    def build_insurer_breakdown(operational_policies)
      total_capital = operational_policies.sum(&:coverage_amount_cents)
      operational_policies
        .group_by(&:insurer)
        .map do |insurer, list|
          cap = list.sum(&:coverage_amount_cents)
          share = total_capital.positive? ? ((cap.to_f / total_capital) * 100).round(1) : ((list.size.to_f / [ operational_policies.size, 1 ].max) * 100).round(1)
          InsurerSlice.new(
            insurer: insurer,
            count: list.size,
            capital_cents: cap,
            share_percentage: share
          )
        end
        .sort_by { |s| [ -s.capital_cents, -s.count, s.insurer ] }
    end

    def health_grade(score, has_operational)
      return "Sem carteira" unless has_operational

      case score
      when 85..100 then "Excelente"
      when 65..84 then "Saudável"
      when 40..64 then "Atenção"
      else "Crítica"
      end
    end
  end
end
