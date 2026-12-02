module Portal
  class BaseController < ApplicationController
    skip_staff_guard
    before_action :require_portal_client_access!
    layout "portal"

    helper_method :portal_client, :assigned_broker

    private

    def portal_client
      current_user&.client_profile
    end

    def assigned_broker
      portal_client&.user
    end

    def require_portal_client_access!
      if current_user&.can?("portal.view_shared_policies") && portal_client.present?
        return
      end

      if current_user&.staff?
        redirect_to root_path, alert: "Você está autenticado como equipe Zurex."
      else
        terminate_session
        redirect_to new_session_path, alert: "Seu acesso ao Portal do Cliente está inativo ou expirou."
      end
    end
  end
end
