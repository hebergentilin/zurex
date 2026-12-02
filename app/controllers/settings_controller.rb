class SettingsController < ApplicationController
  before_action -> { require_permission!("settings.manage") }

  def show
  end

  def update
    if current_user.update(settings_params)
      current_user.policies.operational.includes(:client, :installments, :beneficiaries, :coverages).find_each(&:recalculate_health_score!)
      redirect_to settings_path, notice: "Preferências e percentuais salvos com sucesso!"
    else
      render :show, status: :unprocessable_entity
    end
  end

  private

  def settings_params
    params.require(:user).permit(
      :first_year_commission_rate,
      :renewal_commission_rate,
      :protection_gap_multiple,
      :theme_preference
    )
  end
end
