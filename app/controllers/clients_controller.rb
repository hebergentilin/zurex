class ClientsController < ApplicationController
  before_action -> { require_permission!("clients.manage") }
  before_action :set_client, only: %i[show edit update destroy]

  def index
    scope = current_user.clients.includes(:policies, :activities, portal_user: :role)

    if params[:q].present?
      term = "%#{ActiveRecord::Base.sanitize_sql_like(params[:q].strip)}%"
      scope = scope.where("clients.name ILIKE :q OR clients.email ILIKE :q OR clients.document_number ILIKE :q OR clients.phone ILIKE :q", q: term)
    end

    @clients = scope.order(:name)
    @view_mode = listing_view_mode(:clients)
    @self_signup_links = current_user.client_registration_links.self_signup.recent.limit(10)
  end

  def show
    @activities = @client.activities.includes(:policy).ordered_for_followup
    @new_activity = ClientActivity.new(due_on: Date.current + 3.days, kind: "call")
    @invite_links = @client.registration_links.individual_invite.recent.limit(5)
  end

  def new
    @client = current_user.clients.build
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
