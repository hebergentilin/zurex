module Policies
  class SyncStatusesJob < ApplicationJob
    queue_as :default

    def perform(reference_date = Date.current)
      Policy.where.not(status: "cancelled").includes(:user, :client, :installments, :beneficiaries, :coverages).find_each do |policy|
        Policies::StatusSynchronizer.call(policy, reference_date: reference_date)
      end
    end
  end
end
