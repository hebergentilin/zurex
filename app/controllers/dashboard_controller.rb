class DashboardController < ApplicationController
  before_action :sync_portfolio_statuses!

  def show
    @metrics = Portfolio::DashboardMetrics.call(current_user)
    @urgent_items = Portfolio::RadarBuilder.call(current_user).first(4)
  end
end
