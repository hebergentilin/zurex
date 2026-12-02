class SettingsController < ApplicationController
  before_action -> { require_permission!("settings.manage") }

  def show
    load_admin_management_data if current_user.can?("users.manage")
  end

  def update
    if current_user.update(settings_params)
      current_user.policies.operational.includes(:client, :installments, :beneficiaries, :coverages).find_each(&:recalculate_health_score!)
      redirect_to settings_path, notice: "Preferências e percentuais salvos com sucesso!"
    else
      load_admin_management_data if current_user.can?("users.manage")
      render :show, status: :unprocessable_entity
    end
  end

  private

  def load_admin_management_data
    @roles = Role.includes(:permissions).order(:id)
    @managed_users = User.includes(:role, :client_profile).order(:id)
  end

  def settings_params
    params.require(:user).permit(
      :name,
      :phone,
      :first_year_commission_rate,
      :renewal_commission_rate,
      :protection_gap_multiple,
      :theme_preference
    )
  end
end
