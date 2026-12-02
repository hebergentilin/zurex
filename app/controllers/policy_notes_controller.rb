class PolicyNotesController < ApplicationController
  before_action :set_policy

  def create
    @note = @policy.policy_notes.build(note_params.merge(user: current_user, kind: "manual"))

    if @note.save
      @new_note = PolicyNote.new
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to @policy, notice: "Anotação registrada." }
      end
    else
      @health_result = Policies::HealthScoreCalculator.call(@policy)
      @new_note = @note
      render "policies/show", status: :unprocessable_entity
    end
  end

  def destroy
    @note = @policy.policy_notes.find(params[:id])
    @note.destroy!

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to @policy, status: :see_other, notice: "Anotação removida." }
    end
  end

  private

  def set_policy
    @policy = current_user.policies.includes(:client, :beneficiaries, :coverages, :installments, policy_notes: :user).find(params[:policy_id])
  end

  def note_params
    params.require(:policy_note).permit(:body)
  end
end
