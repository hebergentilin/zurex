class ClientPortalAccessesController < ApplicationController
  before_action -> { require_permission!("clients.grant_access") }
  before_action :set_client

  def create
    if @client.portal_user.present?
      redirect_to @client, alert: "Este cliente já possui um login vinculado."
      return
    end

    client_role = Role.fetch_or_sync!("client")
    portal_user = User.new(
      name: @client.name,
      email_address: access_params[:email_address].presence || @client.email,
      phone: @client.phone,
      password: access_params[:password],
      password_confirmation: access_params[:password_confirmation].presence || access_params[:password],
      role: client_role,
      client_profile: @client,
      active: ActiveModel::Type::Boolean.new.cast(access_params.fetch(:active, true)),
      deactivates_on: access_params[:deactivates_on].presence
    )

    if portal_user.save
      @client.update_column(:email, portal_user.email_address) if @client.email.blank?
      redirect_to @client, notice: "Acesso ao Portal do Cliente ativado para #{portal_user.email_address}!"
    else
      redirect_to @client, alert: "Não foi possível criar o acesso: #{portal_user.errors.full_messages.to_sentence}"
    end
  end

  def update
    portal_user = @client.portal_user
    unless portal_user
      redirect_to @client, alert: "Nenhum login vinculado a este cliente."
      return
    end

    attrs = {
      email_address: access_params[:email_address].presence || portal_user.email_address,
      active: ActiveModel::Type::Boolean.new.cast(access_params[:active]),
      deactivates_on: access_params[:deactivates_on].presence
    }

    if access_params[:password].present?
      attrs[:password] = access_params[:password]
      attrs[:password_confirmation] = access_params[:password_confirmation].presence || access_params[:password]
    end

    if portal_user.update(attrs)
      portal_user.sessions.destroy_all unless portal_user.access_currently_valid?
      redirect_to @client, notice: "Permissão e validade de acesso do cliente atualizadas!"
    else
      redirect_to @client, alert: portal_user.errors.full_messages.to_sentence
    end
  end

  def destroy
    @client.portal_user&.destroy!
    redirect_to @client, status: :see_other, notice: "Login do Portal do Cliente removido."
  end

  private

  def set_client
    @client = current_user.clients.find(params[:client_id])
  end

  def access_params
    params.require(:portal_access).permit(:email_address, :password, :password_confirmation, :active, :deactivates_on)
  end
end
