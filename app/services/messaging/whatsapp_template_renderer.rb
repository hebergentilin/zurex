module Messaging
  class WhatsappTemplateRenderer
    TEMPLATES = {
      "friendly_billing" => "Cobrança amigável",
      "renewal" => "Renovação de vigência",
      "birthday" => "Parabéns de aniversário",
      "coverage_review" => "Revisão de cobertura"
    }.freeze

    Result = Data.define(:template_key, :template_label, :message, :phone_digits, :whatsapp_url)

    def self.call(template_key:, client:, user:, policy: nil, installment: nil, gap_cents: nil)
      new(
        template_key: template_key,
        client: client,
        user: user,
        policy: policy,
        installment: installment,
        gap_cents: gap_cents
      ).call
    end

    def initialize(template_key:, client:, user:, policy: nil, installment: nil, gap_cents: nil)
      @template_key = TEMPLATES.key?(template_key.to_s) ? template_key.to_s : "coverage_review"
      @client = client
      @user = user
      @policy = policy || client&.policies&.reject(&:cancelled?)&.first
      @installment = installment
      @gap_cents = gap_cents
    end

    def call
      msg = build_message
      digits = @client&.whatsapp_digits
      encoded = ERB::Util.url_encode(msg)
      url = digits.present? ? "https://wa.me/#{digits}?text=#{encoded}" : "https://wa.me/?text=#{encoded}"

      Result.new(
        template_key: @template_key,
        template_label: TEMPLATES.fetch(@template_key),
        message: msg,
        phone_digits: digits,
        whatsapp_url: url
      )
    end

    private

    def build_message
      first_name = @client&.first_name.presence || "cliente"
      broker_name = @user&.name.presence || "Equipe Zurex"

      case @template_key
      when "friendly_billing"
        build_billing_message(first_name, broker_name)
      when "renewal"
        build_renewal_message(first_name, broker_name)
      when "birthday"
        build_birthday_message(first_name, broker_name)
      else
        build_coverage_review_message(first_name, broker_name)
      end
    end

    def build_billing_message(first_name, broker_name)
      inst = @installment || @policy&.installments&.find(&:overdue?) || @policy&.installments&.find(&:pending?)
      product = policy_descriptor

      if inst
        amount = brl(inst.amount_cents)
        due = I18n.l(inst.due_date)
        status_phrase = inst.due_date < Date.current ? "ficou pendente em #{due}" : "vence em #{due}"
        "Olá, #{first_name}! Tudo bem? Aqui é #{broker_name}, da Zurex Seguros. Passando para lembrar com carinho que a parcela ##{inst.number} (#{amount}) do seu seguro #{product} #{status_phrase}. Precisa da 2ª via ou de alguma ajuda para manter sua proteção em dia?"
      else
        "Olá, #{first_name}! Tudo bem? Aqui é #{broker_name}, da Zurex Seguros. Estou acompanhando o andamento do seu seguro #{product} e fico à disposição para concluirmos os próximos passos com tranquilidade!"
      end
    end

    def build_renewal_message(first_name, broker_name)
      product = policy_descriptor
      until_str = @policy&.effective_until ? I18n.l(@policy.effective_until) : "em breve"
      "Olá, #{first_name}! Aqui é #{broker_name}, da Zurex Seguros. A vigência da sua apólice #{product} encerra em #{until_str}. Já preparei as opções de renovação para garantirmos continuidade total da sua proteção sem carência. Podemos conversar 5 minutinhos esta semana?"
    end

    def build_birthday_message(first_name, broker_name)
      "Parabéns pelo seu aniversário, #{first_name}! Desejo um novo ciclo repleto de saúde, conquistas e momentos especiais ao lado de quem você ama. Conte sempre comigo e com a Zurex Seguros! Um grande abraço, #{broker_name}."
    end

    def build_coverage_review_message(first_name, broker_name)
      computed_gap = @gap_cents || compute_default_gap_cents
      if computed_gap && computed_gap.positive?
        "Olá, #{first_name}! Aqui é #{broker_name}, da Zurex Seguros. Fiz uma revisão periódica da sua carteira e identifiquei uma oportunidade de complementar sua proteção em cerca de #{brl(computed_gap)} para blindar o padrão de vida da sua família. Topa batermos um papo rápido sobre isso?"
      else
        "Olá, #{first_name}! Aqui é #{broker_name}, da Zurex Seguros. Estou fazendo a revisão anual da sua apólice #{policy_descriptor} (coberturas e beneficiários) para garantir que tudo continue 100% atualizado para sua família. Podemos validar juntos rapidinho?"
      end
    end

    def policy_descriptor
      return "de Vida Individual" unless @policy

      "#{@policy.product_name} (#{@policy.insurer})"
    end

    def compute_default_gap_cents
      return nil unless @client && @client.annual_income_cents.to_i.positive?

      multiple = (@user&.protection_gap_multiple || 10).to_d
      recommended = (BigDecimal(@client.annual_income_cents.to_s) * multiple).round
      current = @client.policies.select(&:under_protection?).sum(&:coverage_amount_cents)
      [ recommended - current, 0 ].max
    end

    def brl(cents)
      ActiveSupport::NumberHelper.number_to_currency(BigDecimal(cents.to_i.to_s) / 100, locale: :"pt-BR")
    end
  end
end
