# Google Calendar import (read only): OAuth with the calendar.readonly scope, then the events of the
# user's main calendar, from PAST_WINDOW ago to FUTURE_WINDOW ahead, copied into calendar_events.
#
# The OAuth client comes from the GOOGLE_CLIENT_ID / GOOGLE_CLIENT_SECRET environment variables or
# from credentials (google.client_id / google.client_secret).
module GoogleCalendar
  SCOPE = "https://www.googleapis.com/auth/calendar.readonly".freeze
  PAST_WINDOW = 30.days
  FUTURE_WINDOW = 90.days

  class Error < StandardError; end
  # The grant was revoked or expired: the user must connect again.
  class AuthorizationError < Error; end

  class << self
    attr_writer :client

    def client
      @client ||= Client.new
    end

    def client_id
      ENV["GOOGLE_CLIENT_ID"].presence || Rails.application.credentials.dig(:google, :client_id)
    end

    def client_secret
      ENV["GOOGLE_CLIENT_SECRET"].presence || Rails.application.credentials.dig(:google, :client_secret)
    end

    def configured?
      client_id.present? && client_secret.present?
    end
  end
end
