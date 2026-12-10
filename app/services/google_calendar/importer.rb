module GoogleCalendar
  # Copies the events of a connection's calendar, within the import window, into calendar_events:
  # new and changed events are upserted, events gone from Google (deleted, cancelled, moved out of
  # the window) are removed. Errors are kept on the connection for the user to see; a revoked grant
  # marks it as needing a new connection.
  class Importer
    Result = Data.define(:ok, :imported, :removed, :error) do
      def ok? = ok
    end

    MAX_PAGES = 20

    def self.call(connection, now: Time.current, client: GoogleCalendar.client)
      new(connection, now: now, client: client).call
    end

    def initialize(connection, now:, client:)
      @connection = connection
      @now = now
      @client = client
    end

    def call
      window = (@now - PAST_WINDOW).beginning_of_day..(@now + FUTURE_WINDOW).end_of_day
      rows = fetch_rows(window)

      removed = 0
      CalendarEvent.transaction do
        CalendarEvent.upsert_all(rows, unique_by: :index_calendar_events_on_connection_and_google_id) if rows.any?
        removed = @connection.events.where.not(google_event_id: rows.map { |row| row[:google_event_id] }).delete_all
      end
      @connection.update!(last_synced_at: @now, last_error: nil, needs_reconnect: false)
      Result.new(ok: true, imported: rows.size, removed: removed, error: nil)
    rescue AuthorizationError
      fail_with("O Google recusou o acesso. Conecte a conta de novo.", needs_reconnect: true)
    rescue Error => e
      fail_with(e.message)
    end

    private

    def fetch_rows(window)
      token = access_token
      rows = []
      page_token = nil

      MAX_PAGES.times do
        page = @client.list_events(token, calendar_id: @connection.calendar_id,
          time_min: window.begin, time_max: window.end, page_token: page_token)
        Array(page["items"]).each do |item|
          row = row_for(item)
          rows << row if row
        end
        page_token = page["nextPageToken"]
        break if page_token.blank?
      end

      rows.uniq { |row| row[:google_event_id] }
    end

    def access_token
      return @connection.access_token if @connection.access_token_fresh?(@now)

      token = @client.refresh(@connection.refresh_token)
      @connection.update!(
        access_token: token.access_token,
        access_token_expires_at: token.expires_at,
        refresh_token: token.refresh_token.presence || @connection.refresh_token
      )
      token.access_token
    end

    def row_for(item)
      return if item["status"] == "cancelled" || item["id"].blank?

      start, finish = item["start"] || {}, item["end"] || {}
      if start["date"]
        start_on = Date.iso8601(start["date"])
        end_on = finish["date"] ? Date.iso8601(finish["date"]) - 1 : start_on
        starts_at = ends_at = nil
        all_day = true
      elsif start["dateTime"]
        starts_at = Time.zone.parse(start["dateTime"])
        ends_at = finish["dateTime"] ? Time.zone.parse(finish["dateTime"]) : starts_at
        start_on = starts_at.to_date
        end_on = ends_at > starts_at ? (ends_at - 1.second).to_date : start_on
        all_day = false
      else
        return
      end

      {
        user_id: @connection.user_id,
        google_calendar_connection_id: @connection.id,
        google_event_id: item["id"].to_s.first(255),
        title: item["summary"].to_s.squish.first(200).presence || "(Sem título)",
        location: item["location"].to_s.squish.first(255).presence,
        start_on: start_on,
        end_on: [ end_on, start_on ].max,
        starts_at: starts_at,
        ends_at: ends_at,
        all_day: all_day,
        html_link: safe_link(item["htmlLink"])
      }
    rescue Date::Error, ArgumentError
      nil
    end

    # Only links to Google Calendar itself are kept (they open the event there).
    def safe_link(url)
      uri = URI.parse(url.to_s)
      url if uri.is_a?(URI::HTTPS) && uri.host.to_s.match?(/\A(www\.)?google\.com\z|\.google\.com\z/)
    rescue URI::InvalidURIError
      nil
    end

    def fail_with(message, needs_reconnect: false)
      @connection.update!(last_error: message.truncate(250), needs_reconnect: needs_reconnect || @connection.needs_reconnect)
      Result.new(ok: false, imported: 0, removed: 0, error: message)
    end
  end
end
