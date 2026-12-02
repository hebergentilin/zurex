class ClientActivitiesController < ApplicationController
  before_action -> { require_permission!("activities.manage") }
  before_action :set_client

  def create
    @activity = @client.activities.build(activity_params.merge(user: current_user))
    if @activity.policy_id.present? && !current_user.policies.where(client_id: @client.id, id: @activity.policy_id).exists?
      @activity.policy_id = nil
    end

    if @activity.save
      @new_activity = ClientActivity.new(due_on: Date.current + 3.days, kind: "call")
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to @client, notice: "Follow-up adicionado à lista do cliente." }
      end
    else
      redirect_to @client, alert: @activity.errors.full_messages.to_sentence
    end
  end

  def toggle_status
    @activity = @client.activities.find(params[:id])
    @activity.toggle_completion!

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to @client, notice: "Status da atividade atualizado." }
    end
  end

  def destroy
    @activity = @client.activities.find(params[:id])
    @activity.destroy!

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to @client, status: :see_other, notice: "Atividade removida." }
    end
  end

  private

  def set_client
    @client = current_user.clients.find(params[:client_id])
  end

  def activity_params
    params.require(:client_activity).permit(:title, :kind, :due_on, :policy_id, :notes)
  end
end
