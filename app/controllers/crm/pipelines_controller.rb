# Fases do CRM: the list of funnels, then one page per funnel with its stages.
class Crm::PipelinesController < ApplicationController
  before_action -> { require_permission!("crm.manage") }

  def index
    CrmPipeline.ensure_defaults!
    @pipelines = CrmPipeline.ordered.includes(:stages).to_a
  end

  def show
    @pipeline = CrmPipeline.fetch!(params[:key])
  rescue ActiveRecord::RecordNotFound, ActiveRecord::RecordInvalid
    redirect_to crm_pipelines_path, alert: "Funil não encontrado."
  end
end
