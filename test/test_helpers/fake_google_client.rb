# Stands in for GoogleCalendar::Client in tests: no network. Pages of events are keyed by page token
# (nil = first page); set `error` to make the next call raise it.
class FakeGoogleClient
  Token = GoogleCalendar::Client::Token

  attr_accessor :pages, :token, :error, :refresh_error
  attr_reader :revoked, :refreshed, :listed_with

  def initialize(pages: { nil => { "items" => [] } }, token: nil)
    @pages = pages
    @token = token || Token.new(access_token: "access-1", refresh_token: "refresh-1", expires_at: 1.hour.from_now,
      email: "corretor@gmail.com", scopes: [ "openid", "email", GoogleCalendar::SCOPE ])
  end

  def authorization_url(redirect_uri:, state:, login_hint: nil)
    "https://accounts.google.com/o/oauth2/v2/auth?#{URI.encode_www_form(redirect_uri: redirect_uri, state: state, login_hint: login_hint)}"
  end

  def exchange_code(_code, redirect_uri:)
    raise error if error

    token
  end

  def refresh(refresh_token)
    raise refresh_error if refresh_error

    @refreshed = refresh_token
    Token.new(access_token: "access-refreshed", refresh_token: nil, expires_at: 1.hour.from_now, email: nil, scopes: [])
  end

  def revoke(token)
    @revoked = token
    true
  end

  def list_events(access_token, calendar_id:, time_min:, time_max:, page_token: nil)
    raise error if error

    @listed_with = { access_token: access_token, calendar_id: calendar_id, time_min: time_min, time_max: time_max }
    pages.fetch(page_token)
  end
end

module GoogleCalendarTestHelper
  def with_google_configured
    ENV["GOOGLE_CLIENT_ID"] = "client-id.apps.googleusercontent.com"
    ENV["GOOGLE_CLIENT_SECRET"] = "client-secret"
    yield
  ensure
    ENV.delete("GOOGLE_CLIENT_ID")
    ENV.delete("GOOGLE_CLIENT_SECRET")
    GoogleCalendar.client = nil
  end

  def google_event(id, summary, start:, finish: nil, **extra)
    to_google = ->(value) { value.is_a?(Date) ? { "date" => value.iso8601 } : { "dateTime" => value.iso8601 } }
    { "id" => id, "status" => "confirmed", "summary" => summary, "start" => to_google.(start), "end" => to_google.(finish || start),
      "htmlLink" => "https://www.google.com/calendar/event?eid=#{id}" }.merge(extra.stringify_keys)
  end

  def connect_google!(user, **attrs)
    user.create_google_calendar_connection!({ google_email: "corretor@gmail.com", access_token: "access-1",
      access_token_expires_at: 1.hour.from_now, refresh_token: "refresh-1" }.merge(attrs))
  end
end
