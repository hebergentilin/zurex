class PoliciesController < ApplicationController
  before_action :sync_portfolio_statuses!, only: %i[index show]
  before_action :set_policy, only: %i[show edit update destroy toggle_shared]

  def index
    scope = current_user.policies.includes(:client, :beneficiaries, :coverages, :installments)
    scope = scope.where(status: params[:status]) if params[:status].present? && Policy.statuses.key?(params[:status])
    scope = scope.where(insurer: params[:insurer]) if params[:insurer].present?

    if params[:q].present?
      term = "%#{ActiveRecord::Base.sanitize_sql_like(params[:q].strip)}%"
      scope = scope.joins(:client).where(
        "clients.name ILIKE :q OR policies.policy_number ILIKE :q OR policies.product_name ILIKE :q OR policies.insurer ILIKE :q",
        q: term
      )
    end

    @policies = scope.order(created_at: :desc)
    @insurers = current_user.policies.distinct.order(:insurer).pluck(:insurer)
    @view_mode = listing_view_mode(:policies)
  end

  def show
    @health_result = Policies::HealthScoreCalculator.call(@policy)
    @new_note = PolicyNote.new
  end

  def new
    client = if params[:client_id].present?
      current_user.clients.find_by(id: params[:client_id]) || Client.new(user: current_user)
    else
      Client.new(user: current_user)
    end

    @policy = current_user.policies.build(
      client: client,
      status: "active",
      payment_frequency: "monthly",
      effective_from: Date.current,
      effective_until: Date.current + 1.year,
      shared_with_client: true
    )
    @policy.beneficiaries.build(relationship: "Cônjuge", percentage: 100)
    @policy.coverages.build(name: "Morte Qualquer Causa")
    load_existing_clients
  end

  def create
    @policy = current_user.policies.build(policy_params)
    assign_selected_client(@policy)

    if @policy.save
      Policies::InstallmentGenerator.call(@policy)
      @policy.recalculate_health_score!
      @policy.policy_notes.create!(
        user: current_user,
        kind: "status_change",
        body: "Apólice cadastrada como #{@policy.status_label}."
      )
      redirect_to @policy, notice: "Apólice cadastrada com sucesso!"
    else
      ensure_nested_placeholders(@policy)
      load_existing_clients
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    ensure_nested_placeholders(@policy)
    load_existing_clients
  end

  def update
    assign_selected_client(@policy)

    if @policy.update(policy_params)
      Policies::InstallmentGenerator.call(@policy)
      Policies::StatusSynchronizer.call(@policy, actor: current_user)
      redirect_to @policy, notice: "Apólice atualizada com sucesso!"
    else
      ensure_nested_placeholders(@policy)
      load_existing_clients
      render :edit, status: :unprocessable_entity
    end
  end

  def toggle_shared
    require_permission!("policies.share")
    return if performed?

    @policy.update!(shared_with_client: !@policy.shared_with_client?)
    state_msg = @policy.shared_with_client? ? "compartilhada no Portal do Cliente" : "ocultada do Portal do Cliente"
    @policy.policy_notes.create!(
      user: current_user,
      kind: "status_change",
      body: "Apólice #{state_msg}."
    )

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace("policy_header_summary", partial: "policies/header_summary", locals: { policy: @policy })
      end
      format.html { redirect_back fallback_location: policy_path(@policy), notice: "Apólice #{state_msg}." }
    end
  end

  def destroy
    @policy.destroy!
    redirect_to policies_path, status: :see_other, notice: "Apólice removida da carteira."
  end

  private

  def set_policy
    @policy = current_user.policies
      .includes(:client, :beneficiaries, :coverages, :installments, policy_notes: :user)
      .find(params[:id])
  end

  def load_existing_clients
    @existing_clients = current_user.clients.order(:name)
  end

  def assign_selected_client(policy)
    selected_id = params[:existing_client_id].presence
    return unless selected_id

    existing = current_user.clients.find_by(id: selected_id)
    return unless existing

    policy.client = existing
    if params.dig(:policy, :client_attributes).present?
      client_attrs = policy_params[:client_attributes].to_h.except("id")
      existing.assign_attributes(client_attrs.compact_blank)
    end
  end

  def ensure_nested_placeholders(policy)
    policy.beneficiaries.build(relationship: "Cônjuge") if policy.beneficiaries.empty?
    policy.coverages.build(name: "Morte Qualquer Causa") if policy.coverages.empty?
  end

  def policy_params
    params.require(:policy).permit(
      :policy_number,
      :insurer,
      :product_name,
      :status,
      :proposal_submitted_at,
      :effective_from,
      :effective_until,
      :coverage_amount,
      :installment_amount,
      :payment_frequency,
      :is_renewal,
      :commission_rate_override,
      :shared_with_client,
      client_attributes: %i[id name document_number birth_date phone email annual_income notes],
      beneficiaries_attributes: %i[id name relationship percentage _destroy],
      coverages_attributes: %i[id name insured_amount notes _destroy]
    )
  end
end
