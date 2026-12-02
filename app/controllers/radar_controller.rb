class RadarController < ApplicationController
  before_action :sync_portfolio_statuses!

  def show
    @all_items = Portfolio::RadarBuilder.call(current_user)
    @selected_category = params[:category].presence
    @items = @selected_category ? @all_items.select { |i| i.category == @selected_category } : @all_items
    @counts_by_category = @all_items.group_by(&:category).transform_values(&:size)
  end
end
