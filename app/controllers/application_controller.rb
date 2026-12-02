class ApplicationController < ActionController::Base
  include Authentication
  include Authorization

  allow_browser versions: :modern
  stale_when_importmap_changes

  LISTING_VIEWS = %w[cards list].freeze

  helper_method :current_user, :radar_alert_count, :pending_followups_count

  private

  # Cards or list for an index page. `?view=` switches it and a cookie remembers the choice per listing.
  def listing_view_mode(listing)
    cookie_name = :"#{listing}_view"

    if params[:view].in?(LISTING_VIEWS)
      cookies[cookie_name] = { value: params[:view], expires: 1.year, same_site: :lax, httponly: true }
    end

    cookies[cookie_name].presence_in(LISTING_VIEWS) || LISTING_VIEWS.first
  end

  def current_user
    Current.user
  end

  def radar_alert_count
    return 0 unless current_user&.staff?

    @radar_alert_count ||= Portfolio::RadarBuilder.call(current_user).size
  end

  def pending_followups_count
    return 0 unless current_user&.staff?

    @pending_followups_count ||= ClientActivity
      .joins(:client)
      .where(clients: { user_id: current_user.id }, status: "pending")
      .where("due_on <= ?", Date.current)
      .count
  end

  def sync_portfolio_statuses!
    return unless current_user&.staff?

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
