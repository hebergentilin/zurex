class ProtectionGapsController < ApplicationController
  def show
    @multiple = params[:multiple].presence ? params[:multiple].to_d : current_user.protection_gap_multiple
    @analysis = Portfolio::ProtectionGapAnalyzer.call(current_user, multiple: @multiple)
  end
end
