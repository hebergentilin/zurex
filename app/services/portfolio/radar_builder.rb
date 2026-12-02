module Portfolio
  class RadarBuilder
    RadarItem = Data.define(
      :id,
      :priority_rank,
      :sort_key,
      :severity,
      :category,
      :category_label,
      :title,
      :subtitle,
      :badge_text,
      :policy,
      :client,
      :installment,
      :whatsapp_template
    )

    CATEGORY_LABELS = {
      "overdue_installment" => "Parcela em atraso",
      "expiring_policy" => "Fim de vigência",
      "upcoming_installment" => "Parcela a vencer",
      "stalled_proposal" => "Proposta parada",
      "invalid_beneficiaries" => "Beneficiários ≠ 100%",
      "policy_anniversary" => "Aniversário da apólice",
      "client_birthday" => "Aniversário de cliente"
    }.freeze

    def self.call(user, reference_date: Date.current, category: nil)
      new(user, reference_date: reference_date, category: category).call
    end

    def initialize(user, reference_date: Date.current, category: nil)
      @user = user
      @reference_date = reference_date
      @category = category.presence
    end

    def call
      policies = @user.policies.includes(:client, :installments, :beneficiaries).to_a
      operational_policies = policies.reject(&:cancelled?)
      clients = @user.clients.includes(:policies).to_a

      items = []
      collect_overdue_installments(operational_policies, items)
      collect_expiring_policies(operational_policies, items)
      collect_upcoming_installments(operational_policies, items)
      collect_stalled_proposals(operational_policies, items)
      collect_invalid_beneficiaries(operational_policies, items)
      collect_policy_anniversaries(operational_policies, items)
      collect_client_birthdays(clients, items)

      sorted = items.sort_by { |item| [ item.priority_rank, item.sort_key, item.id ] }
      @category ? sorted.select { |i| i.category == @category } : sorted
    end

    private

    # 1. Parcelas em atraso (mais urgente)
    def collect_overdue_installments(policies, items)
      policies.each do |policy|
        next if policy.proposal?

        policy.installments.each do |inst|
          next if inst.paid? || inst.cancelled?
          next unless inst.overdue? || inst.due_date < @reference_date

          days = (@reference_date - inst.due_date).to_i
          items << RadarItem.new(
            id: "overdue-inst-#{inst.id}",
            priority_rank: 10,
            sort_key: -days,
            severity: :critical,
            category: "overdue_installment",
            category_label: CATEGORY_LABELS["overdue_installment"],
            title: "#{policy.client.name} — Parcela ##{inst.number} vencida",
            subtitle: "#{policy.insurer} (#{policy.product_name}) • Venceu em #{I18n.l(inst.due_date)}",
            badge_text: days.positive? ? "#{days}d em atraso" : "Venceu",
            policy: policy,
            client: policy.client,
            installment: inst,
            whatsapp_template: "friendly_billing"
          )
        end
      end
    end

    # 2. Fim de vigência próximo (<= 30 dias) ou já vencida
    def collect_expiring_policies(policies, items)
      policies.each do |policy|
        next if policy.proposal? || policy.effective_until.blank?

        days_left = (policy.effective_until - @reference_date).to_i
        next if days_left > 30

        badge =
          if days_left.negative?
            "Vencida há #{days_left.abs}d"
          elsif days_left.zero?
            "Vence hoje"
          else
            "Vence em #{days_left}d"
          end

        items << RadarItem.new(
          id: "expiring-policy-#{policy.id}",
          priority_rank: 20,
          sort_key: days_left,
          severity: days_left <= 7 ? :critical : :high,
          category: "expiring_policy",
          category_label: CATEGORY_LABELS["expiring_policy"],
          title: "#{policy.client.name} — Renovação de vigência",
          subtitle: "#{policy.insurer} (#{policy.product_name}) • Fim em #{I18n.l(policy.effective_until)}",
          badge_text: badge,
          policy: policy,
          client: policy.client,
          installment: nil,
          whatsapp_template: "renewal"
        )
      end
    end

    # 3. Parcelas perto de vencer (próximos 7 dias)
    def collect_upcoming_installments(policies, items)
      policies.each do |policy|
        next if policy.proposal?

        policy.installments.each do |inst|
          next unless inst.pending? && inst.due_date >= @reference_date

          days_until = (inst.due_date - @reference_date).to_i
          next if days_until > 7

          items << RadarItem.new(
            id: "upcoming-inst-#{inst.id}",
            priority_rank: 30,
            sort_key: days_until,
            severity: :high,
            category: "upcoming_installment",
            category_label: CATEGORY_LABELS["upcoming_installment"],
            title: "#{policy.client.name} — Parcela ##{inst.number} perto de vencer",
            subtitle: "#{policy.insurer} (#{policy.product_name}) • Vencimento #{I18n.l(inst.due_date)}",
            badge_text: days_until.zero? ? "Vence hoje" : "Em #{days_until}d",
            policy: policy,
            client: policy.client,
            installment: inst,
            whatsapp_template: "friendly_billing"
          )
        end
      end
    end

    # 4. Proposta parada há 15 dias ou mais
    def collect_stalled_proposals(policies, items)
      policies.each do |policy|
        next unless policy.stalled_proposal?(@reference_date)

        age = policy.proposal_age_days(@reference_date)
        items << RadarItem.new(
          id: "stalled-proposal-#{policy.id}",
          priority_rank: 40,
          sort_key: -age,
          severity: :medium,
          category: "stalled_proposal",
          category_label: CATEGORY_LABELS["stalled_proposal"],
          title: "#{policy.client.name} — Proposta parada",
          subtitle: "#{policy.insurer} (#{policy.product_name}) • Enviada em #{I18n.l(policy.proposal_submitted_at)}",
          badge_text: "Parada há #{age}d",
          policy: policy,
          client: policy.client,
          installment: nil,
          whatsapp_template: "friendly_billing"
        )
      end
    end

    # 5. Beneficiários errados (ausentes ou soma != 100%)
    def collect_invalid_beneficiaries(policies, items)
      policies.each do |policy|
        next if policy.beneficiaries_consistent?

        sum_val = policy.beneficiaries_percentage_sum
        detail =
          if policy.active_beneficiaries.empty?
            "Nenhum beneficiário indicado na apólice"
          else
            sum_fmt = format("%.2f", sum_val).sub(/\.00\z/, "").tr(".", ",")
            "Soma atual dos percentuais está em #{sum_fmt}% (deve fechar 100%)"
          end

        items << RadarItem.new(
          id: "invalid-beneficiaries-#{policy.id}",
          priority_rank: 50,
          sort_key: (100 - sum_val.to_f).abs * -1,
          severity: :medium,
          category: "invalid_beneficiaries",
          category_label: CATEGORY_LABELS["invalid_beneficiaries"],
          title: "#{policy.client.name} — Ajustar beneficiários",
          subtitle: "#{policy.insurer} (#{policy.product_name}) • #{detail}",
          badge_text: policy.active_beneficiaries.empty? ? "0%" : "#{sum_val.to_f.round(1)}%",
          policy: policy,
          client: policy.client,
          installment: nil,
          whatsapp_template: "coverage_review"
        )
      end
    end

    # 6. Aniversário da apólice (próximos 15 dias)
    def collect_policy_anniversaries(policies, items)
      policies.each do |policy|
        next unless policy.under_protection?

        days = policy.days_until_anniversary(@reference_date)
        next if days.nil? || days > 15

        anniv_date = policy.next_anniversary(@reference_date)
        years = anniv_date.year - policy.effective_from.year

        items << RadarItem.new(
          id: "policy-anniv-#{policy.id}",
          priority_rank: 60,
          sort_key: days,
          severity: :low,
          category: "policy_anniversary",
          category_label: CATEGORY_LABELS["policy_anniversary"],
          title: "#{policy.client.name} — #{years}º aniversário da apólice",
          subtitle: "#{policy.insurer} (#{policy.product_name}) • Data #{I18n.l(anniv_date)}",
          badge_text: days.zero? ? "Hoje" : "Em #{days}d",
          policy: policy,
          client: policy.client,
          installment: nil,
          whatsapp_template: "coverage_review"
        )
      end
    end

    # 7. Aniversário de cliente (próximos 7 dias)
    def collect_client_birthdays(clients, items)
      clients.each do |client|
        days = client.days_until_birthday(@reference_date)
        next if days.nil? || days > 7

        bday = client.next_birthday(@reference_date)
        turning_age = bday.year - client.birth_date.year
        primary_policy = client.policies.reject(&:cancelled?).first || client.policies.first

        items << RadarItem.new(
          id: "client-bday-#{client.id}",
          priority_rank: 70,
          sort_key: days,
          severity: :low,
          category: "client_birthday",
          category_label: CATEGORY_LABELS["client_birthday"],
          title: "#{client.name} faz aniversário#{days.zero? ? ' hoje!' : ''}",
          subtitle: "Completa #{turning_age} anos em #{I18n.l(bday, format: :short)}",
          badge_text: days.zero? ? "Hoje!" : "Em #{days}d",
          policy: primary_policy,
          client: client,
          installment: nil,
          whatsapp_template: "birthday"
        )
      end
    end
  end
end
