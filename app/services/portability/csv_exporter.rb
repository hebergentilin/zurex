require "csv"

module Portability
  class CsvExporter
    UTF8_BOM = "\xEF\xBB\xBF"

    HEADERS = [
      "Segurado",
      "CPF",
      "Nascimento",
      "Telefone",
      "Renda Anual (R$)",
      "Número da Apólice",
      "Seguradora",
      "Produto",
      "Status",
      "Início Vigência",
      "Fim Vigência",
      "Capital Segurado (R$)",
      "Parcela (R$)",
      "Periodicidade",
      "Prêmio Anual (R$)",
      "Comissão Estimada/Ano (R$)",
      "Nota de Saúde",
      "Soma Beneficiários (%)",
      "Coberturas"
    ].freeze

    def self.call(user)
      new(user).call
    end

    def initialize(user)
      @user = user
    end

    def call
      policies = @user.policies.includes(:client, :beneficiaries, :coverages).order(created_at: :desc)

      csv_body = CSV.generate(col_sep: ";") do |csv|
        csv << HEADERS

        policies.each do |policy|
          client = policy.client
          csv << [
            client.name,
            client.document_number,
            client.birth_date ? I18n.l(client.birth_date) : "",
            client.phone,
            decimal_str(client.annual_income_cents),
            policy.policy_number,
            policy.insurer,
            policy.product_name,
            policy.status_label,
            policy.effective_from ? I18n.l(policy.effective_from) : "",
            policy.effective_until ? I18n.l(policy.effective_until) : "",
            decimal_str(policy.coverage_amount_cents),
            decimal_str(policy.installment_amount_cents),
            policy.frequency_label,
            decimal_str(policy.annualized_premium_cents),
            decimal_str(policy.estimated_annual_commission_cents),
            policy.health_score,
            format("%.2f", policy.beneficiaries_percentage_sum).tr(".", ","),
            policy.coverages.map(&:name).join(" | ")
          ]
        end
      end

      "#{UTF8_BOM}#{csv_body}"
    end

    private

    def decimal_str(cents)
      format("%.2f", BigDecimal(cents.to_i.to_s) / 100).tr(".", ",")
    end
  end
end
