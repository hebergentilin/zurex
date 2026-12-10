module GoogleCalendar
  class SyncJob < ApplicationJob
    queue_as :default
    discard_on ActiveJob::DeserializationError

    def perform(connection_id)
      connection = GoogleCalendarConnection.find_by(id: connection_id)
      Importer.call(connection) if connection && !connection.needs_reconnect?
    end
  end
end
