class ClientsController < ApplicationController
  before_action -> { require_permission!("clients.manage") }
  before_action :set_client, only: %i[show edit update destroy]

  def index
    scope = current_user.clients.includes(:policies, :tasks, portal_user: :role)

    if params[:q].present?
      term = "%#{ActiveRecord::Base.sanitize_sql_like(params[:q].strip)}%"
      scope = scope.where("clients.name ILIKE :q OR clients.email ILIKE :q OR clients.document_number ILIKE :q OR clients.phone ILIKE :q", q: term)
    end

    @clients = scope.order(:name)
    @view_mode = listing_view_mode(:clients)
    @self_signup_links = current_user.client_registration_links.self_signup.recent.limit(10)
  end

  def show
    @tasks = @client.tasks.includes(:client, :policy, deal: %i[crm_stage client])
      .order(Arel.sql("CASE WHEN tasks.status IN ('pending', 'in_progress') THEN 0 ELSE 1 END"), :due_on, Arel.sql("tasks.due_time ASC NULLS FIRST"))
      .limit(30)
    @invite_links = @client.registration_links.individual_invite.recent.limit(5)
  end

  def new
    # Optional prefill, e.g. "Cadastrar cliente" from a won lead in the Funil de Vendas.
    prefill = params.fetch(:client, {}).permit(:name, :phone, :email)
    @client = current_user.clients.build(prefill)
  end

  def create
    @client = current_user.clients.build(client_params)

    if @client.save
      redirect_to @client, notice: "Cliente cadastrado com sucesso!"
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @client.update(client_params)
      redirect_to @client, notice: "Cadastro do cliente atualizado!"
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @client.destroy!
    redirect_to clients_path, status: :see_other, notice: "Cliente removido da carteira."
  end

  private

  def set_client
    @client = current_user.clients.includes(:policies, portal_user: :role).find(params[:id])
  end

  def client_params
    params.require(:client).permit(:name, :document_number, :birth_date, :phone, :email, :annual_income, :notes)
  end
end
