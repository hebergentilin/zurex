# "Meu perfil" for staff (admin and broker): own name, e-mail and phone, plus password change.
# Portal clients have their own page (Portal::ProfilesController) with password change only.
class ProfilesController < ApplicationController
  include OwnPasswordChange

  # Edits a fresh copy, so a failed validation never leaks into Current.user (sidebar, permissions).
  before_action { @user = User.find(current_user.id) }

  def show
  end

  def update
    attrs = profile_params

    if attrs[:email_address].present? && attrs[:email_address].strip.downcase != @user.email_address &&
        !@user.authenticate(params.dig(:user, :current_password).to_s)
      @user.assign_attributes(attrs)
      @user.errors.add(:base, "Para trocar o e-mail de acesso, confirme sua senha atual.")
      render :show, status: :unprocessable_entity
      return
    end

    if @user.update(attrs)
      redirect_to profile_path, notice: "Dados pessoais atualizados."
    else
      render :show, status: :unprocessable_entity
    end
  end

  def update_password
    if change_own_password(@user)
      redirect_to profile_path, notice: "Senha alterada. Outras sessões abertas com a senha antiga foram encerradas."
    else
      render :show, status: :unprocessable_entity
    end
  end

  private

  def profile_params
    params.require(:user).permit(:name, :email_address, :phone)
  end
end
