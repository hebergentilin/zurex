# Funil de Vendas: the signed-in user's opportunities on a Kanban of the "Vendas" funnel.
class DealsController < ApplicationController
  before_action -> { require_permission!("deals.manage") }
  before_action :set_deal, only: %i[edit update destroy move]
  before_action :load_form_options, only: %i[new create edit update]

  PRODUCT_SUGGESTIONS = [
    "Seguro de Vida",
    "Vida em Grupo",
    "Seguro Residencial",
    "Responsabilidade Civil",
    "Seguro Auto",
    "Consórcio"
  ].freeze

  def index
    load_board
  end

  def new
    client = current_user.clients.find_by(id: params[:client_id])
    @deal = current_user.deals.build(client: client, crm_stage: @pipeline.first_stage)
  end

  def create
    @deal = current_user.deals.build(deal_params)

    if @deal.save
      redirect_to deals_path, notice: "Oportunidade \"#{@deal.title}\" criada em #{@deal.crm_stage.name}."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @deal.update(deal_params)
      redirect_to deals_path, notice: "Oportunidade \"#{@deal.title}\" atualizada."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @deal.destroy!
    redirect_to deals_path, notice: "Oportunidade \"#{@deal.title}\" excluída.", status: :see_other
  end

  def move
    stage = CrmPipeline.sales.stages.find_by(id: params[:stage])
    return head(:unprocessable_entity) unless stage

    @deal.move_to!(stage)
    load_board

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to deals_path, notice: "Oportunidade movida para #{stage.name}." }
    end
  end

  private

  def set_deal
    @deal = current_user.deals.find(params[:id])
  end

  def load_form_options
    @pipeline = CrmPipeline.sales
    @clients = current_user.clients.order(:name)
  end

  def deal_params
    permitted = params.require(:deal).permit(
      :title, :client_id, :contact_name, :contact_phone, :contact_email, :product_interest,
      :estimated_premium, :expected_close_on, :crm_stage_id, :notes
    )
    # Only the user's own clients and the sales funnel's stages can be referenced.
    permitted[:client_id] = nil if permitted[:client_id].present? && !@clients.exists?(id: permitted[:client_id])
    permitted[:crm_stage_id] = nil if permitted.key?(:crm_stage_id) && !@pipeline.stages.exists?(id: permitted[:crm_stage_id])
    permitted
  end

  def load_board
    @pipeline = CrmPipeline.sales
    deals = current_user.deals.on_board.includes(:client, :crm_stage)
      .order(Arel.sql("expected_close_on ASC NULLS LAST"), updated_at: :desc).to_a

    @columns = @pipeline.stages.map do |stage|
      stage_deals = deals.select { |d| d.crm_stage_id == stage.id }
      { stage: stage, deals: stage_deals, total_cents: stage_deals.sum(&:estimated_premium_cents) }
    end
    open_deals = deals.reject(&:closed_at)
    @open_count = open_deals.size
    @open_total_cents = open_deals.sum(&:estimated_premium_cents)
    @won_total_cents = deals.select { |d| d.crm_stage.outcome_won? }.sum(&:estimated_premium_cents)
  end
end
