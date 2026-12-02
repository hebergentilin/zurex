module Policies
  class HealthScoreCalculator
    Factor = Data.define(:label, :delta, :kind)
    Result = Data.define(:score, :grade, :factors)

    def self.call(policy, reference_date: Date.current)
      new(policy, reference_date: reference_date).call
    end

    def initialize(policy, reference_date: Date.current)
      @policy = policy
      @reference_date = reference_date
    end

    def call
      if @policy.cancelled?
        return Result.new(
          score: 0,
          grade: "Cancelada",
          factors: [ Factor.new("Apólice cancelada", -100, :penalty) ]
        )
      end

      points = 100
      factors = []

      # 1. Pagamentos / Parcelas
      overdue_count = count_overdue_installments
      if overdue_count.positive?
        penalty = [ 35 + ((overdue_count - 1) * 10), 55 ].min
        points -= penalty
        factors << Factor.new("#{overdue_count} parcela(s) em atraso", -penalty, :penalty)
      elsif !@policy.proposal?
        factors << Factor.new("Parcelas em dia", 0, :positive)
      end

      # 2. Beneficiários (100%)
      if @policy.beneficiaries_consistent?
        factors << Factor.new("Beneficiários fechando 100%", 0, :positive)
      elsif @policy.active_beneficiaries.empty?
        points -= 20
        factors << Factor.new("Sem beneficiários cadastrados", -20, :penalty)
      else
        sum_fmt = format("%.2f", @policy.beneficiaries_percentage_sum).sub(/\.00\z/, "").tr(".", ",")
        points -= 20
        factors << Factor.new("Beneficiários somam #{sum_fmt}% (ideal: 100%)", -20, :penalty)
      end

      # 3. Coberturas contratadas
      if @policy.active_coverages.any?
        factors << Factor.new("Coberturas detalhadas (#{@policy.active_coverages.size})", 0, :positive)
      else
        points -= 10
        factors << Factor.new("Coberturas contratadas não detalhadas", -10, :penalty)
      end

      # 4. Vigência / Tramitação de proposta
      if @policy.proposal?
        if @policy.stalled_proposal?(@reference_date)
          points -= 25
          factors << Factor.new("Proposta parada há #{@policy.proposal_age_days(@reference_date)} dias", -25, :penalty)
        else
          factors << Factor.new("Proposta recente em andamento", 0, :positive)
        end
      elsif @policy.expired? || (@policy.effective_until.present? && @policy.effective_until < @reference_date)
        points -= 40
        factors << Factor.new("Vigência vencida — requer renovação", -40, :penalty)
      elsif @policy.effective_until.present? && (@policy.effective_until - @reference_date).to_i <= 30
        days_left = (@policy.effective_until - @reference_date).to_i
        points -= 10
        factors << Factor.new("Fim de vigência próximo (#{days_left} dias)", -10, :penalty)
      else
        factors << Factor.new("Vigência ativa e regular", 0, :positive)
      end

      # 5. Adequação de capital / renda do segurado
      evaluate_protection_adequacy(factors).tap { |delta| points += delta }

      final_score = points.clamp(0, 100)
      Result.new(score: final_score, grade: grade_for(final_score), factors: factors)
    end

    private

    def count_overdue_installments
      @policy.installments.count do |inst|
        !inst.marked_for_destruction? &&
          !inst.paid? &&
          !inst.cancelled? &&
          (inst.overdue? || (inst.due_date.present? && inst.due_date < @reference_date))
      end
    end

    def evaluate_protection_adequacy(factors)
      client = @policy.client
      if client.nil? || client.annual_income_cents.to_i <= 0
        factors << Factor.new("Renda anual do segurado não informada", -5, :penalty)
        return -5
      end

      multiple = (@policy.user&.protection_gap_multiple || 10).to_d
      recommended_cents = (BigDecimal(client.annual_income_cents.to_s) * multiple).round
      return 0 if recommended_cents <= 0

      if @policy.coverage_amount_cents < (recommended_cents * BigDecimal("0.5"))
        factors << Factor.new("Capital cobre menos de 50% da meta de proteção", -5, :penalty)
        -5
      else
        factors << Factor.new("Capital alinhado à renda do segurado", 0, :positive)
        0
      end
    end

    def grade_for(score)
      case score
      when 85..100 then "Excelente"
      when 65..84 then "Saudável"
      when 40..64 then "Atenção"
      else "Crítica"
      end
    end
  end
end
