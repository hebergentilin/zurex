module Portal
  # "Meu perfil" in the client portal: shows the client's access data and lets them change their password.
  # Personal data is kept on the client's record by the broker, so it is read-only here.
  class ProfilesController < BaseController
    include OwnPasswordChange

    before_action { @user = User.find(current_user.id) }

    def show
    end

    def update_password
      if change_own_password(@user)
        redirect_to portal_profile_path, notice: "Senha alterada. Outras sessões abertas com a senha antiga foram encerradas."
      else
        render :show, status: :unprocessable_entity
      end
    end
  end
end
