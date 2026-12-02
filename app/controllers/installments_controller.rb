class InstallmentsController < ApplicationController
  before_action :set_policy_and_installment

  def toggle_paid
    if @installment.paid?
      @installment.update!(
        status: @installment.due_date < Date.current ? "overdue" : "pending",
        paid_on: nil
      )
      note_text = "Pagamento da parcela ##{@installment.number} revertido para aberto."
    else
      @installment.update!(status: "paid", paid_on: Date.current)
      note_text = "Parcela ##{@installment.number} marcada como paga em #{I18n.l(Date.current)}."
    end

    @policy.policy_notes.create!(user: current_user, kind: "payment", body: note_text)
    @policy.installments.reload
    Policies::StatusSynchronizer.call(@policy, actor: current_user)
    @health_result = Policies::HealthScoreCalculator.call(@policy)

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_back fallback_location: policy_path(@policy), notice: note_text }
    end
  end

  private

  def set_policy_and_installment
    @policy = current_user.policies.includes(:client, :installments, :beneficiaries, :coverages, policy_notes: :user).find(params[:policy_id])
    @installment = @policy.installments.find(params[:id])
  end
end
