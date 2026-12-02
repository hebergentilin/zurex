class ClientRegistrationLinksController < ApplicationController
  before_action -> { require_permission!("clients.grant_access") }

  def create
    client = link_params[:client_id].present? ? current_user.clients.find(link_params[:client_id]) : nil
    days = (link_params[:expires_in_days].presence || 7).to_i.clamp(1, 90)

    link = current_user.client_registration_links.build(
      client: client,
      kind: client ? "individual_invite" : "self_signup",
      label: link_params[:label].presence,
      expires_at: days.days.from_now,
      portal_access_deactivates_on: link_params[:portal_access_deactivates_on].presence,
      max_uses: client ? 1 : link_params[:max_uses].presence
    )

    if link.save
      target = client ? client_path(client) : clients_path
      redirect_to target, notice: "Link de cadastro gerado! Copie e compartilhe com o cliente."
    else
      redirect_back fallback_location: clients_path, alert: link.errors.full_messages.to_sentence
    end
  end

  def destroy
    link = current_user.client_registration_links.find(params[:id])
    target = link.client ? client_path(link.client) : clients_path
    link.update!(active: false)
    redirect_to target, status: :see_other, notice: "Link compartilhável revogado."
  end

  private

  def link_params
    params.require(:client_registration_link).permit(:client_id, :label, :expires_in_days, :portal_access_deactivates_on, :max_uses)
  end
end
