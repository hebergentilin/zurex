module Public
  class ClientOnboardingsController < ApplicationController
    allow_unauthenticated_access
    layout "public_onboarding"

    before_action :load_link

    def show
      return render :expired, status: :gone unless @link&.usable?

      @client = @link.client || Client.new
      @portal_user = User.new(email_address: @client.email)
    end

    def submit
      return render :expired, status: :gone unless @link&.usable?

      @client = @link.client || @link.user.clients.build
      @client.assign_attributes(onboarding_client_params)

      client_role = Role.fetch_or_sync!("client")
      @portal_user = User.new(
        name: @client.name,
        email_address: onboarding_user_params[:email_address].presence || @client.email,
        phone: @client.phone,
        password: onboarding_user_params[:password],
        password_confirmation: onboarding_user_params[:password_confirmation],
        role: client_role,
        client_profile: @client,
        active: true,
        deactivates_on: @link.portal_access_deactivates_on
      )
      @client.email ||= @portal_user.email_address

      ActiveRecord::Base.transaction do
        @client.save!
        @portal_user.client_profile = @client
        @portal_user.save!
        @link.register_usage!
      end

      if @portal_user.access_currently_valid?
        terminate_session if authenticated?
        start_new_session_for(@portal_user)
        redirect_to portal_root_path, notice: "Cadastro concluído! Bem-vindo(a) ao Portal do Cliente Zurex."
      else
        redirect_to new_session_path, notice: "Cadastro registrado com sucesso! Aguarde a liberação do seu corretor."
      end
    rescue ActiveRecord::RecordInvalid
      render :show, status: :unprocessable_entity
    end

    private

    def load_link
      @link = ClientRegistrationLink.includes(:user, :client).find_by(token: params[:token])
    end

    def onboarding_client_params
      params.require(:client).permit(:name, :document_number, :birth_date, :phone, :email, :annual_income)
    end

    def onboarding_user_params
      params.require(:portal_user).permit(:email_address, :password, :password_confirmation)
    end
  end
end
