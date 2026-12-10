module Portability
  class BackupImporter
    class InvalidBackupError < StandardError; end

    Result = Data.define(:clients_count, :policies_count)

    # Backups before schema 3 stored the renewal stage as a fixed key.
    LEGACY_RENEWAL_STAGES = {
      "upcoming" => "Próximos Aniversários",
      "analyzing" => "Em Análise",
      "contacted" => "Contato Feito",
      "proposal" => "Revisão / Proposta",
      "completed" => "Concluído"
    }.freeze

    def self.call(user, raw_json, replace_existing: false)
      new(user, raw_json, replace_existing: replace_existing).call
    end

    def initialize(user, raw_json, replace_existing: false)
      @user = user
      @raw_json = raw_json
      @replace_existing = replace_existing
    end

    def call
      data = parse_and_validate!
      imported_clients = 0
      imported_policies = 0

      ActiveRecord::Base.transaction do
        if @replace_existing
          @user.tasks.destroy_all
          @user.deals.destroy_all
          @user.policies.destroy_all
          @user.clients.destroy_all
        end

        import_settings!(data["settings"]) if data["settings"].is_a?(Hash)

        imported_by_name = {}
        @imported_policies_by_number = {}
        Array(data["clients"]).each do |client_data|
          client = @user.clients.create!(
            name: client_data.fetch("name"),
            document_number: client_data["document_number"],
            birth_date: parse_date(client_data["birth_date"]),
            phone: client_data["phone"],
            email: client_data["email"],
            annual_income_cents: client_data.fetch("annual_income_cents", 0).to_i,
            notes: client_data["notes"]
          )
          imported_clients += 1
          imported_by_name[client.name] ||= client

          # Backups before schema 4 kept the follow-ups inside each client.
          Array(client_data["activities"]).each do |act_data|
            import_task!(act_data.merge("client_name" => nil), client: client)
          end

          Array(client_data["policies"]).each do |policy_data|
            import_policy!(client, policy_data)
            imported_policies += 1
          end
        end

        deals_by_title = {}
        Array(data["deals"]).each do |deal_data|
          deal = import_deal!(deal_data, imported_by_name)
          deals_by_title[deal.title] ||= deal
        end

        Array(data["tasks"]).each do |task_data|
          deal = deals_by_title[task_data["deal_title"]] if task_data["deal_title"].present?
          import_task!(task_data, client: (imported_by_name[task_data["client_name"]] unless deal), deal: deal)
        end
      end

      Result.new(clients_count: imported_clients, policies_count: imported_policies)
    rescue KeyError, ActiveRecord::RecordInvalid => e
      raise InvalidBackupError, "Arquivo de backup inválido: #{e.message}"
    end

    private

    def parse_and_validate!
      raise InvalidBackupError, "Nenhum conteúdo JSON informado." if @raw_json.blank?

      parsed = JSON.parse(@raw_json.to_s)
      unless parsed.is_a?(Hash) && parsed["clients"].is_a?(Array)
        raise InvalidBackupError, "Estrutura de backup Zurex Vida não reconhecida."
      end

      parsed
    rescue JSON::ParserError
      raise InvalidBackupError, "O arquivo enviado não é um JSON válido."
    end

    def import_settings!(settings)
      attrs = {}
      attrs[:first_year_commission_rate] = settings["first_year_commission_rate"] if settings.key?("first_year_commission_rate")
      attrs[:renewal_commission_rate] = settings["renewal_commission_rate"] if settings.key?("renewal_commission_rate")
      attrs[:protection_gap_multiple] = settings["protection_gap_multiple"] if settings.key?("protection_gap_multiple")
      attrs[:theme_preference] = settings["theme_preference"] if settings["theme_preference"].in?(User::THEMES)
      @user.update!(attrs) if attrs.any?
    end

    def import_policy!(client, policy_data)
      policy = @user.policies.create!(
        client: client,
        policy_number: policy_data["policy_number"],
        insurer: policy_data.fetch("insurer"),
        product_name: policy_data.fetch("product_name"),
        status: policy_data.fetch("status", "active"),
        proposal_submitted_at: parse_date(policy_data["proposal_submitted_at"]),
        effective_from: parse_date(policy_data["effective_from"]),
        effective_until: parse_date(policy_data["effective_until"]),
        coverage_amount_cents: policy_data.fetch("coverage_amount_cents", 0).to_i,
        installment_amount_cents: policy_data.fetch("installment_amount_cents", 0).to_i,
        payment_frequency: policy_data.fetch("payment_frequency", "monthly"),
        is_renewal: ActiveModel::Type::Boolean.new.cast(policy_data["is_renewal"]) || false,
        shared_with_client: ActiveModel::Type::Boolean.new.cast(policy_data["shared_with_client"]) || false,
        crm_stage: renewal_stage_for(policy_data),
        anniversary_target_year: policy_data["anniversary_target_year"],
        commission_rate_override: policy_data["commission_rate_override"]
      )

      Array(policy_data["beneficiaries"]).each do |b|
        policy.beneficiaries.create!(
          name: b.fetch("name"),
          relationship: b.fetch("relationship", "Cônjuge"),
          percentage: b.fetch("percentage")
        )
      end

      Array(policy_data["coverages"]).each do |c|
        policy.coverages.create!(
          name: c.fetch("name"),
          insured_amount_cents: c.fetch("insured_amount_cents", 0).to_i,
          notes: c["notes"]
        )
      end

      if policy_data["installments"].present?
        Array(policy_data["installments"]).each do |i|
          policy.installments.create!(
            number: i.fetch("number").to_i,
            due_date: parse_date(i.fetch("due_date")),
            amount_cents: i.fetch("amount_cents", 0).to_i,
            status: i.fetch("status", "pending"),
            paid_on: parse_date(i["paid_on"])
          )
        end
      else
        Policies::InstallmentGenerator.call(policy)
      end

      Array(policy_data["policy_notes"]).each do |n|
        policy.policy_notes.create!(
          user: @user,
          kind: n.fetch("kind", "manual"),
          body: n.fetch("body"),
          created_at: n["created_at"].present? ? Time.zone.parse(n["created_at"]) : Time.current
        )
      end

      policy.reload
      Policies::StatusSynchronizer.call(policy, actor: @user)
      @imported_policies_by_number[policy.policy_number] ||= policy if policy.policy_number.present?
      policy
    end

    def import_task!(task_data, client: nil, deal: nil)
      policy = @imported_policies_by_number[task_data["policy_number"]] if task_data["policy_number"].present?
      policy = nil if policy && (deal || (client && policy.client_id != client.id))

      @user.tasks.create!(
        title: task_data.fetch("title"),
        notes: task_data["notes"],
        kind: task_data["kind"].presence_in(Task::KIND_LABELS.keys) || "other",
        status: task_data["status"].presence_in(Task::STATUS_LABELS.keys) || "pending",
        priority: task_data["priority"].presence_in(Task::PRIORITY_LABELS.keys) || "medium",
        client: client,
        deal: deal,
        policy: policy,
        start_on: parse_date(task_data["start_on"]),
        start_time: task_data["start_time"].presence,
        due_on: parse_date(task_data["due_on"]) || parse_date(task_data["completed_at"]) || Date.current,
        due_time: task_data["due_time"].presence,
        estimate_minutes: task_data["estimate_minutes"],
        reminder_minutes: task_data["reminder_minutes"].presence&.to_i.then { |m| m if Task::REMINDER_LABELS.key?(m) },
        recurrence: task_data["recurrence"].presence_in(Task::RECURRENCE_LABELS.keys) || "none",
        completed_at: task_data["completed_at"].present? ? Time.zone.parse(task_data["completed_at"]) : nil
      )
    end

    def import_deal!(deal_data, clients_by_name)
      stage = sales_stages[deal_data["crm_stage"]] || CrmPipeline.sales.first_stage
      @user.deals.create!(
        title: deal_data.fetch("title"),
        client: clients_by_name[deal_data["client_name"]],
        contact_name: deal_data["contact_name"].presence || (deal_data["client_name"] unless clients_by_name[deal_data["client_name"]]),
        contact_phone: deal_data["contact_phone"],
        contact_email: deal_data["contact_email"],
        product_interest: deal_data["product_interest"],
        estimated_premium_cents: deal_data.fetch("estimated_premium_cents", 0).to_i,
        expected_close_on: parse_date(deal_data["expected_close_on"]),
        crm_stage: stage,
        closed_at: deal_data["closed_at"].present? ? Time.zone.parse(deal_data["closed_at"]) : nil,
        notes: deal_data["notes"]
      )
    end

    # Matched by name; unknown names (stages renamed or removed since the backup) fall in the first stage.
    def renewal_stage_for(policy_data)
      name = policy_data["crm_stage"].presence || LEGACY_RENEWAL_STAGES[policy_data["anniversary_stage"]]
      renewal_stages[name]
    end

    def renewal_stages
      @renewal_stages ||= CrmPipeline.renewals.stages.index_by(&:name)
    end

    def sales_stages
      @sales_stages ||= CrmPipeline.sales.stages.index_by(&:name)
    end

    def parse_date(value)
      return nil if value.blank?

      Date.parse(value.to_s)
    end
  end
end
