module Portability
  class BackupExporter
    SCHEMA_VERSION = 4

    def self.call(user)
      new(user).call
    end

    def initialize(user)
      @user = user
    end

    def call
      payload = {
        app: "Zurex Vida",
        schema_version: SCHEMA_VERSION,
        exported_at: Time.current.iso8601,
        settings: {
          first_year_commission_rate: @user.first_year_commission_rate.to_f,
          renewal_commission_rate: @user.renewal_commission_rate.to_f,
          protection_gap_multiple: @user.protection_gap_multiple.to_f,
          theme_preference: @user.theme_preference
        },
        clients: serialize_clients,
        deals: serialize_deals,
        tasks: serialize_tasks
      }

      JSON.pretty_generate(payload)
    end

    private

    def serialize_clients
      @user.clients.includes(policies: [ :beneficiaries, :coverages, :installments, :policy_notes ]).order(:id).map do |client|
        {
          name: client.name,
          document_number: client.document_number,
          birth_date: client.birth_date&.iso8601,
          phone: client.phone,
          email: client.email,
          annual_income_cents: client.annual_income_cents,
          notes: client.notes,
          policies: client.policies.sort_by(&:id).map { |policy| serialize_policy(policy) }
        }
      end
    end

    # Deals point to their client by name; stages go by name, since ids differ between installations.
    def serialize_deals
      @user.deals.includes(:client, :crm_stage).order(:id).map do |deal|
        {
          title: deal.title,
          client_name: deal.client&.name,
          contact_name: deal.contact_name,
          contact_phone: deal.contact_phone,
          contact_email: deal.contact_email,
          product_interest: deal.product_interest,
          estimated_premium_cents: deal.estimated_premium_cents,
          expected_close_on: deal.expected_close_on&.iso8601,
          crm_stage: deal.crm_stage.name,
          closed_at: deal.closed_at&.iso8601,
          notes: deal.notes
        }
      end
    end

    # Agenda tasks point to their client, deal and policy by name, title and number.
    def serialize_tasks
      @user.tasks.includes(:client, :deal, :policy).order(:id).map do |task|
        {
          title: task.title,
          notes: task.notes,
          kind: task.kind,
          status: task.status,
          priority: task.priority,
          client_name: task.client&.name,
          deal_title: task.deal&.title,
          policy_number: task.policy&.policy_number,
          start_on: task.start_on&.iso8601,
          start_time: task.start_time&.strftime("%H:%M"),
          due_on: task.due_on.iso8601,
          due_time: task.due_time&.strftime("%H:%M"),
          estimate_minutes: task.estimate_minutes,
          reminder_minutes: task.reminder_minutes,
          recurrence: task.recurrence,
          completed_at: task.completed_at&.iso8601
        }
      end
    end

    def serialize_policy(policy)
      {
        policy_number: policy.policy_number,
        insurer: policy.insurer,
        product_name: policy.product_name,
        status: policy.status,
        proposal_submitted_at: policy.proposal_submitted_at&.iso8601,
        effective_from: policy.effective_from&.iso8601,
        effective_until: policy.effective_until&.iso8601,
        coverage_amount_cents: policy.coverage_amount_cents,
        installment_amount_cents: policy.installment_amount_cents,
        payment_frequency: policy.payment_frequency,
        is_renewal: policy.is_renewal,
        commission_rate_override: policy.commission_rate_override&.to_f,
        shared_with_client: policy.shared_with_client,
        crm_stage: policy.crm_stage&.name,
        anniversary_target_year: policy.anniversary_target_year,
        health_score: policy.health_score,
        beneficiaries: policy.beneficiaries.map do |b|
          { name: b.name, relationship: b.relationship, percentage: b.percentage.to_f }
        end,
        coverages: policy.coverages.map do |c|
          { name: c.name, insured_amount_cents: c.insured_amount_cents, notes: c.notes }
        end,
        installments: policy.installments.map do |i|
          {
            number: i.number,
            due_date: i.due_date.iso8601,
            amount_cents: i.amount_cents,
            status: i.status,
            paid_on: i.paid_on&.iso8601
          }
        end,
        policy_notes: policy.policy_notes.reverse.map do |n|
          { kind: n.kind, body: n.body, created_at: n.created_at.iso8601 }
        end
      }
    end
  end
end
