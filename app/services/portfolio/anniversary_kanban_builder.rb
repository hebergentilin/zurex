module Portfolio
  class AnniversaryKanbanBuilder
    WINDOWS = {
      "30" => "Próximos 30 dias",
      "60" => "Próximos 60 dias",
      "90" => "Próximos 90 dias",
      "180" => "Próximos 6 meses",
      "all" => "Todas as vigentes (12 meses)"
    }.freeze

    Card = Data.define(
      :policy,
      :client,
      :anniversary_date,
      :days_until,
      :completing_years,
      :stage
    )

    Board = Data.define(:window_key, :columns, :total_cards)

    def self.call(user, window: "90", reference_date: Date.current)
      new(user, window: window, reference_date: reference_date).call
    end

    def initialize(user, window: "90", reference_date: Date.current)
      @user = user
      @window_key = WINDOWS.key?(window.to_s) ? window.to_s : "90"
      @reference_date = reference_date
    end

    def call
      policies = @user.policies
        .where(status: %w[active overdue expired])
        .where.not(effective_from: nil)
        .includes(:client)
        .to_a

      cards = policies.filter_map { |policy| build_card(policy) }
      cards.sort_by! { |c| [ c.days_until, c.client.name ] }

      columns = Policy::ANNIVERSARY_STAGES.each_with_object({}) do |(stage_key, stage_label), memo|
        memo[stage_key] = {
          key: stage_key,
          label: stage_label,
          cards: cards.select { |c| c.stage == stage_key }
        }
      end

      Board.new(window_key: @window_key, columns: columns, total_cards: cards.size)
    end

    private

    def build_card(policy)
      anniv_date = policy.next_anniversary(@reference_date)
      return nil unless anniv_date

      days = (anniv_date - @reference_date).to_i
      if @window_key != "all" && days > @window_key.to_i
        # Keep in-progress/completed cards of current target year visible or strictly respect window
        return nil
      end

      effective_stage = normalized_stage_for(policy, anniv_date.year)
      years = [ anniv_date.year - policy.effective_from.year, 1 ].max

      Card.new(
        policy: policy,
        client: policy.client,
        anniversary_date: anniv_date,
        days_until: days,
        completing_years: years,
        stage: effective_stage
      )
    end

    def normalized_stage_for(policy, target_year)
      if policy.anniversary_target_year.present? && policy.anniversary_target_year < target_year
        policy.update_columns(anniversary_stage: "upcoming", anniversary_target_year: target_year)
        return "upcoming"
      end

      policy.anniversary_stage
    end
  end
end
