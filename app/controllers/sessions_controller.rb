class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[new create]
  skip_staff_guard only: :destroy
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_session_path, alert: "Muitas tentativas. Aguarde alguns instantes." }

  def new
    return unless authenticated?

    redirect_to(current_user.portal_client? ? portal_root_path : root_path)
  end

  def create
    user = User.includes(:role).authenticate_by(params.permit(:email_address, :password))

    if user.nil?
      redirect_to new_session_path, alert: "E-mail ou senha inválidos."
    elsif !user.access_currently_valid?
      redirect_to new_session_path, alert: "Seu acesso está inativo ou expirou. Fale com seu corretor Zurex."
    else
      start_new_session_for user
      redirect_to after_authentication_url(user), notice: "Bem-vindo(a), #{user.name}!"
    end
  end

  def destroy
    terminate_session
    redirect_to new_session_path, status: :see_other, notice: "Sessão encerrada com segurança."
  end
end
