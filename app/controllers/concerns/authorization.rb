module Authorization
  extend ActiveSupport::Concern

  included do
    before_action :require_staff_access!
  end

  class_methods do
    def skip_staff_guard(**options)
      skip_before_action :require_staff_access!, **options
    end
  end

  private

  def require_staff_access!
    return unless current_user
    return if current_user.staff? && current_user.access_currently_valid?

    if current_user.portal_client?
      respond_to do |format|
        format.html { redirect_to portal_root_path, alert: "Área exclusiva para corretores e administradores da Zurex." }
        format.any { head :forbidden }
      end
    else
      terminate_session
      redirect_to new_session_path, alert: "Seu acesso não possui permissão ativa."
    end
  end

  def require_permission!(permission_key)
    return if current_user&.can?(permission_key)

    respond_to do |format|
      format.html { redirect_back fallback_location: root_path, alert: "Você não tem permissão para realizar esta ação." }
      format.any { head :forbidden }
    end
  end
end
