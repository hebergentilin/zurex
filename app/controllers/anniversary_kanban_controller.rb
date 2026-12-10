class AnniversaryKanbanController < ApplicationController
  before_action -> { require_permission!("kanban.manage") }

  def show
    @window = params[:window].presence || "90"
    @board = Portfolio::AnniversaryKanbanBuilder.call(current_user, window: @window)
  end

  def move
    @policy = current_user.policies.find(params[:policy_id])
    target_stage = CrmPipeline.renewals.stages.find_by(id: params[:stage])

    unless target_stage
      head :unprocessable_entity
      return
    end

    @policy.move_anniversary_stage!(target_stage, actor: current_user)
    @window = params[:window].presence || "90"
    @board = Portfolio::AnniversaryKanbanBuilder.call(current_user, window: @window)

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to anniversary_kanban_path(window: @window), notice: "Apólice movida para #{@policy.anniversary_stage_label}." }
    end
  end
end
