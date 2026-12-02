module Admin
  # User management (admin only: users.manage). Team members (admin/broker) are created here; portal client
  # logins are created from the client's record, but can be edited, deactivated or deleted here too.
  class UsersController < ApplicationController
    before_action -> { require_permission!("users.manage") }
    before_action :set_user, only: %i[edit update destroy]
    before_action :load_staff_roles, only: %i[new create edit update]

    def index
      @roles = Role.includes(:permissions).order(:id)
      @users = User.includes(:role, :client_profile).order(:name)
    end

    def new
      @user = User.new(role: Role.find_by(key: "broker"), active: true)
    end

    def create
      @user = User.new(user_params.except(:role_id))
      @user.role = staff_role_from_params || @staff_roles.find { |r| r.key == "broker" }
      @user.active = true if user_params[:active].nil?

      if @user.password.blank?
        @user.errors.add(:password, "precisa ser informada")
        render :new, status: :unprocessable_entity
      elsif @user.save
        redirect_to admin_users_path, notice: "Usuário #{@user.name} (#{@user.role.name}) criado."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      attrs = user_params.except(:role_id)
      attrs = attrs.except(:password, :password_confirmation) if attrs[:password].blank?
      new_role = staff_role_from_params unless @user.portal_client?
      password_changed = attrs.key?(:password)

      if @user == current_user
        if attrs.key?(:active) && !ActiveModel::Type::Boolean.new.cast(attrs[:active])
          return redirect_to(edit_admin_user_path(@user), alert: "Você não pode desativar sua própria conta.")
        end
        if new_role && new_role != @user.role
          return redirect_to(edit_admin_user_path(@user), alert: "Você não pode alterar o seu próprio perfil de acesso.")
        end
      end

      @user.assign_attributes(attrs)
      @user.role = new_role if new_role

      if @user.save
        if !@user.access_currently_valid? || (password_changed && @user != current_user)
          @user.sessions.destroy_all
        end
        redirect_to admin_users_path, notice: "Usuário #{@user.name} atualizado."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if @user == current_user
        redirect_to admin_users_path, alert: "Você não pode remover a sua própria conta."
      elsif (blockers = @user.deletion_blockers).any?
        redirect_to admin_users_path,
          alert: "#{@user.name} não pode ser removido(a) porque possui #{blockers.to_sentence}. Desative o acesso para preservar esses dados."
      else
        @user.destroy!
        redirect_to admin_users_path, notice: "Usuário #{@user.name} removido."
      end
    end

    private

    def set_user
      @user = User.find(params[:id])
    end

    def load_staff_roles
      @staff_roles = Role.where.not(key: "client").order(:id)
    end

    # Only team roles can be assigned here: a portal client login always belongs to a client record.
    def staff_role_from_params
      @staff_roles.find_by(id: user_params[:role_id]) if user_params[:role_id].present?
    end

    def user_params
      params.require(:user).permit(:name, :email_address, :phone, :role_id, :active, :deactivates_on,
        :password, :password_confirmation)
    end
  end
end
