class ApplicationController < ActionController::Base
  include Authentication

  allow_browser versions: :modern
  stale_when_importmap_changes

  helper_method :current_user, :radar_alert_count

  private

  def current_user
    Current.user
  end

  def radar_alert_count
    return 0 unless current_user

    @radar_alert_count ||= Portfolio::RadarBuilder.call(current_user).size
  end

  def sync_portfolio_statuses!
    return unless current_user

    stale_policies = current_user.policies
      .where(status: %w[active overdue])
      .left_joins(:installments)
      .where(
        "(installments.status = 'pending' AND installments.due_date < :today) OR (policies.effective_until < :today AND policies.status = 'active')",
        today: Date.current
      )
      .distinct

    stale_policies.includes(:installments, :beneficiaries, :coverages, :client).find_each do |policy|
      Policies::StatusSynchronizer.call(policy, actor: current_user)
    end
  end
end
