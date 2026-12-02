module Portfolio
  class ProtectionGapAnalyzer
    ClientGap = Data.define(
      :client,
      :annual_income_cents,
      :multiple,
      :recommended_cents,
      :current_coverage_cents,
      :gap_cents,
      :coverage_pct,
      :active_policies_count,
      :primary_policy
    )

    Summary = Data.define(
      :multiple,
      :total_recommended_cents,
      :total_current_cents,
      :total_gap_cents,
      :clients_with_gap_count,
      :clients_without_income_count,
      :items
    )

    def self.call(user, multiple: nil)
      new(user, multiple: multiple).call
    end

    def initialize(user, multiple: nil)
      @user = user
      raw_multiple = multiple.presence ? multiple.to_d : user.protection_gap_multiple.to_d
      @multiple = raw_multiple.clamp(BigDecimal("1"), BigDecimal("50"))
    end

    def call
      clients = @user.clients.includes(:policies).to_a

      items = clients.map do |client|
        protected_policies = client.policies.select(&:under_protection?)
        current_cents = protected_policies.sum(&:coverage_amount_cents)
        income_cents = client.annual_income_cents.to_i
        recommended_cents = (BigDecimal(income_cents.to_s) * @multiple).round
        gap_cents = [ recommended_cents - current_cents, 0 ].max

        pct =
          if recommended_cents.positive?
            ((current_cents.to_f / recommended_cents) * 100).round(1)
          elsif current_cents.positive?
            100.0
          else
            0.0
          end

        ClientGap.new(
          client: client,
          annual_income_cents: income_cents,
          multiple: @multiple,
          recommended_cents: recommended_cents,
          current_coverage_cents: current_cents,
          gap_cents: gap_cents,
          coverage_pct: pct,
          active_policies_count: protected_policies.size,
          primary_policy: protected_policies.first || client.policies.first
        )
      end

      sorted = items.sort_by { |item| [ -item.gap_cents, -item.annual_income_cents, item.client.name ] }

      Summary.new(
        multiple: @multiple,
        total_recommended_cents: sorted.sum(&:recommended_cents),
        total_current_cents: sorted.sum(&:current_coverage_cents),
        total_gap_cents: sorted.sum(&:gap_cents),
        clients_with_gap_count: sorted.count { |i| i.gap_cents.positive? },
        clients_without_income_count: sorted.count { |i| i.annual_income_cents <= 0 },
        items: sorted
      )
    end
  end
end
