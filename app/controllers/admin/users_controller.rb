module Admin
  class UsersController < ApplicationController
    before_action -> { require_permission!("users.manage") }

    def create
      role = Role.find_by!(key: user_create_params[:role_key])
      if role.key == "client"
        redirect_to settings_path, alert: "Logins de clientes devem ser criados pela ficha do cliente."
        return
      end

      user = User.new(
        name: user_create_params[:name],
        email_address: user_create_params[:email_address],
        phone: user_create_params[:phone],
        password: user_create_params[:password],
        password_confirmation: user_create_params[:password],
        role: role,
        active: true,
        deactivates_on: user_create_params[:deactivates_on].presence
      )

      if user.save
        redirect_to settings_path, notice: "Usuário #{user.name} (#{role.name}) criado com sucesso!"
      else
        redirect_to settings_path, alert: user.errors.full_messages.to_sentence
      end
    end

    def update
      target = User.find(params[:id])
      attrs = {
        active: ActiveModel::Type::Boolean.new.cast(user_update_params[:active]),
        deactivates_on: user_update_params[:deactivates_on].presence
      }

      if user_update_params[:role_id].present? && !target.portal_client?
        new_role = Role.find(user_update_params[:role_id])
        attrs[:role] = new_role unless new_role.key == "client"
      end

      if target == current_user && !attrs[:active]
        redirect_to settings_path, alert: "Você não pode desativar sua própria conta administrativa."
        return
      end

      if target.update(attrs)
        target.sessions.destroy_all unless target.access_currently_valid?
        redirect_to settings_path, notice: "Acesso de #{target.name} atualizado."
      else
        redirect_to settings_path, alert: target.errors.full_messages.to_sentence
      end
    end

    private

    def user_create_params
      params.require(:user).permit(:name, :email_address, :phone, :password, :role_key, :deactivates_on)
    end

    def user_update_params
      params.require(:user).permit(:role_id, :active, :deactivates_on)
    end
  end
end
