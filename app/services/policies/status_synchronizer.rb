module Policies
  class StatusSynchronizer
    def self.call(policy, reference_date: Date.current, actor: nil)
      new(policy, reference_date: reference_date, actor: actor).call
    end

    def initialize(policy, reference_date: Date.current, actor: nil)
      @policy = policy
      @reference_date = reference_date
      @actor = actor || policy.user
    end

    def call
      sync_installment_statuses!
      sync_policy_status! unless @policy.cancelled? || @policy.proposal?
      @policy.recalculate_health_score!(@reference_date)
      @policy
    end

    private

    def sync_installment_statuses!
      @policy.installments.each do |installment|
        next if installment.paid? || installment.cancelled?

        desired = installment.due_date < @reference_date ? "overdue" : "pending"
        installment.update_column(:status, desired) if installment.status != desired
      end
    end

    def sync_policy_status!
      has_overdue_installments = @policy.installments.any? { |i| i.overdue? }
      is_past_expiration = @policy.effective_until.present? && @policy.effective_until < @reference_date

      target_status =
        if has_overdue_installments
          "overdue"
        elsif is_past_expiration
          "expired"
        else
          "active"
        end

      return if @policy.status == target_status

      previous_status = @policy.status
      @policy.update_column(:status, target_status)
      @policy.status = target_status

      record_transition_note(previous_status, target_status)
    end

    def record_transition_note(previous_status, target_status)
      return unless @policy.persisted? && @actor

      message =
        case target_status
        when "overdue"
          "Apólice entrou em atraso automaticamente por parcela vencida."
        when "expired"
          "Vigência da apólice encerrada em #{I18n.l(@policy.effective_until)}."
        when "active"
          previous_status == "overdue" ? "Parcelas regularizadas — apólice voltou ao status Vigente." : "Status atualizado para Vigente."
        end

      @policy.policy_notes.create!(user: @actor, kind: "status_change", body: message) if message
    end
  end
end
