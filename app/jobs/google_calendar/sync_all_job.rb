module GoogleCalendar
  # Recurring (config/recurring.yml): imports every working connection.
  class SyncAllJob < ApplicationJob
    queue_as :default

    def perform
      return unless GoogleCalendar.configured?

      GoogleCalendarConnection.active.joins(:user).where(users: { active: true }).find_each do |connection|
        SyncJob.perform_later(connection.id)
      end
    end
  end
end
