# Lets the signed-in user change their own password ("Meu perfil"), for staff and portal clients alike.
# The current password is required, and every other session of the user is ended on success.
module OwnPasswordChange
  extend ActiveSupport::Concern

  included do
    rate_limit to: 10, within: 3.minutes, only: :update_password,
      with: -> { redirect_to url_for(action: :show), alert: "Muitas tentativas. Tente novamente em alguns minutos." }
  end

  private

  # Returns true when the password was changed; otherwise fills @password_errors for the view.
  def change_own_password(user)
    attrs = params.require(:password_change).permit(:current_password, :password, :password_confirmation)
    @password_errors = []

    if !user.authenticate(attrs[:current_password].to_s)
      @password_errors << "A senha atual não confere."
    elsif attrs[:password].blank?
      @password_errors << "Informe a nova senha."
    elsif !user.update(password: attrs[:password], password_confirmation: attrs[:password_confirmation])
      @password_errors.concat(user.errors.full_messages)
    end

    return false if @password_errors.any?

    user.sessions.where.not(id: Current.session&.id).destroy_all
    true
  end
end
