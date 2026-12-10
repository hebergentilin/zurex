require "test_helper"

class GoogleCalendarTest < ActiveSupport::TestCase
  include GoogleCalendarTestHelper
  include ActiveJob::TestHelper

  Response = Struct.new(:code, :body)

  setup do
    @user = users(:one)
    @now = Time.zone.local(2026, 12, 10, 12, 0)
  end

  # --- Client (HTTP layer, with a fake transport) ---

  test "authorization url asks for offline, read-only calendar access" do
    with_google_configured do
      url = URI(GoogleCalendar::Client.new.authorization_url(redirect_uri: "https://app.zurex.com.br/google/callback", state: "abc", login_hint: "a@b.c"))
      params = URI.decode_www_form(url.query).to_h
      assert_equal "accounts.google.com", url.host
      assert_equal [ "client-id.apps.googleusercontent.com", "code", "offline", "consent", "abc", "a@b.c" ],
        params.values_at("client_id", "response_type", "access_type", "prompt", "state", "login_hint")
      assert_includes params["scope"].split, GoogleCalendar::SCOPE
      assert_not_includes params["scope"], "calendar.events"
    end
  end

  test "exchanging the code reads the tokens and the e-mail of the id token" do
    with_google_configured do
      payload = Base64.urlsafe_encode64({ email: "corretor@gmail.com" }.to_json, padding: false)
      sent = nil
      transport = ->(uri, request) do
        sent = [ uri.to_s, URI.decode_www_form(request.body).to_h ]
        Response.new("200", { access_token: "at", refresh_token: "rt", expires_in: 3599, scope: "openid #{GoogleCalendar::SCOPE}", id_token: "h.#{payload}.s" }.to_json)
      end

      token = GoogleCalendar::Client.new(transport: transport).exchange_code("the-code", redirect_uri: "https://x/cb")
      assert_equal [ "at", "rt", "corretor@gmail.com" ], [ token.access_token, token.refresh_token, token.email ]
      assert_includes token.scopes, GoogleCalendar::SCOPE
      assert_in_delta Time.current + 3599, token.expires_at, 5
      assert_equal GoogleCalendar::Client::TOKEN_URL, sent[0]
      assert_equal [ "the-code", "authorization_code", "client-secret" ], sent[1].values_at("code", "grant_type", "client_secret")
    end
  end

  test "a revoked grant raises an authorization error, other failures a plain error" do
    with_google_configured do
      revoked = GoogleCalendar::Client.new(transport: ->(*) { Response.new("400", { error: "invalid_grant", error_description: "Token has been expired or revoked." }.to_json) })
      assert_raises(GoogleCalendar::AuthorizationError) { revoked.refresh("rt") }

      unauthorized = GoogleCalendar::Client.new(transport: ->(*) { Response.new("401", { error: { message: "Invalid Credentials" } }.to_json) })
      assert_raises(GoogleCalendar::AuthorizationError) do
        unauthorized.list_events("at", calendar_id: "primary", time_min: @now, time_max: @now + 1.day)
      end

      broken = GoogleCalendar::Client.new(transport: ->(*) { Response.new("503", "<html>down</html>") })
      error = assert_raises(GoogleCalendar::Error) { broken.refresh("rt") }
      assert_match "503", error.message

      no_token = GoogleCalendar::Client.new(transport: ->(*) { Response.new("200", "{}") })
      assert_raises(GoogleCalendar::Error) { no_token.refresh("rt") }
    end
  end

  test "events are listed with the bearer token, expanded and limited to the window" do
    with_google_configured do
      seen = nil
      transport = ->(uri, request) do
        seen = [ uri, request["Authorization"] ]
        Response.new("200", { items: [ { id: "e1" } ], nextPageToken: "p2" }.to_json)
      end
      page = GoogleCalendar::Client.new(transport: transport)
        .list_events("at", calendar_id: "primary", time_min: @now, time_max: @now + 1.day, page_token: "p1")

      assert_equal "p2", page["nextPageToken"]
      assert_equal "Bearer at", seen[1]
      assert_equal "/calendar/v3/calendars/primary/events", seen[0].path
      query = URI.decode_www_form(seen[0].query).to_h
      assert_equal [ "true", "p1", @now.iso8601 ], query.values_at("singleEvents", "pageToken", "timeMin")
    end
  end

  test "revoking never raises" do
    with_google_configured do
      assert GoogleCalendar::Client.new(transport: ->(*) { Response.new("200", "") }).revoke("t")
      assert_not GoogleCalendar::Client.new(transport: ->(*) { raise SocketError }).revoke("t")
    end
  end

  test "network failures become a readable error" do
    with_google_configured do
      client = GoogleCalendar::Client.new
      error = assert_raises(GoogleCalendar::Error) do
        client.send(:net_http, URI("https://127.0.0.1:1/x"), Net::HTTP::Get.new(URI("https://127.0.0.1:1/x")))
      end
      assert_match "Sem conexão com o Google", error.message
    end
  end

  # --- Importer ---

  test "imports timed, all-day and multi-day events, skips cancelled ones, and pages through results" do
    connection = connect_google!(@user)
    client = FakeGoogleClient.new(pages: {
      nil => { "items" => [
        google_event("dentista", "Dentista", start: Time.zone.local(2026, 12, 10, 17, 30), finish: Time.zone.local(2026, 12, 10, 18, 30), location: "Rua A, 10"),
        google_event("ferias", "Férias", start: Date.new(2026, 12, 21), finish: Date.new(2026, 12, 24)),
        google_event("cancelado", "Cancelado", start: Time.zone.local(2026, 12, 11, 9), status: "cancelled")
      ], "nextPageToken" => "2" },
      "2" => { "items" => [
        google_event("almoco", "", start: Time.zone.local(2026, 12, 17, 12, 30), finish: Time.zone.local(2026, 12, 17, 14), htmlLink: "https://evil.example/x")
      ] }
    })

    result = GoogleCalendar::Importer.call(connection, now: @now, client: client)
    assert result.ok?
    assert_equal 3, result.imported
    assert_equal "access-1", client.listed_with[:access_token]
    assert_equal Time.zone.local(2026, 11, 10), client.listed_with[:time_min]
    assert_equal Time.zone.local(2027, 3, 10).end_of_day, client.listed_with[:time_max]

    events = @user.calendar_events.index_by(&:google_event_id)
    assert_equal %w[almoco dentista ferias], events.keys.sort
    dentist = events["dentista"]
    assert_equal [ "Dentista", "Rua A, 10", false, Date.new(2026, 12, 10), "17:30", "17:30–18:30" ],
      [ dentist.title, dentist.location, dentist.all_day, dentist.start_on, dentist.time_label, dentist.period_label ]
    vacation = events["ferias"]
    assert_equal [ true, Date.new(2026, 12, 21), Date.new(2026, 12, 23), "Até 23/12", "21/12 a 23/12" ],
      [ vacation.all_day, vacation.start_on, vacation.end_on, vacation.time_label, vacation.period_label ]
    assert_equal "Dia todo", vacation.time_label(Date.new(2026, 12, 23))
    assert_equal [ "(Sem título)", nil ], [ events["almoco"].title, events["almoco"].html_link ]
    assert_equal @now, connection.reload.last_synced_at
  end

  test "a later import updates changed events and removes deleted ones" do
    connection = connect_google!(@user)
    client = FakeGoogleClient.new(pages: { nil => { "items" => [
      google_event("a", "Reunião", start: Time.zone.local(2026, 12, 12, 10)),
      google_event("b", "Some depois", start: Time.zone.local(2026, 12, 13, 10))
    ] } })
    GoogleCalendar::Importer.call(connection, now: @now, client: client)

    client.pages = { nil => { "items" => [ google_event("a", "Reunião remarcada", start: Time.zone.local(2026, 12, 14, 15)) ] } }
    result = GoogleCalendar::Importer.call(connection, now: @now, client: client)

    assert_equal 1, result.removed
    event = @user.calendar_events.sole
    assert_equal [ "a", "Reunião remarcada", Date.new(2026, 12, 14) ], [ event.google_event_id, event.title, event.start_on ]
  end

  test "an expired access token is refreshed first" do
    connection = connect_google!(@user, access_token_expires_at: @now - 1.minute)
    client = FakeGoogleClient.new

    GoogleCalendar::Importer.call(connection, now: @now, client: client)
    assert_equal "refresh-1", client.refreshed
    assert_equal "access-refreshed", client.listed_with[:access_token]
    assert_equal [ "access-refreshed", "refresh-1" ], [ connection.reload.access_token, connection.refresh_token ]
  end

  test "tokens are encrypted at rest" do
    connection = connect_google!(@user)
    raw = GoogleCalendarConnection.connection.select_one("SELECT access_token, refresh_token FROM google_calendar_connections WHERE id = #{connection.id}")
    assert_not_includes raw.values.join, "refresh-1"
    assert_equal "refresh-1", connection.reload.refresh_token
  end

  test "a revoked grant asks for a new connection; other errors are kept and retried later" do
    connection = connect_google!(@user, access_token_expires_at: @now - 1.minute)
    client = FakeGoogleClient.new
    client.refresh_error = GoogleCalendar::AuthorizationError.new("revoked")

    result = GoogleCalendar::Importer.call(connection, now: @now, client: client)
    assert_not result.ok?
    assert connection.reload.needs_reconnect?
    assert_match "Conecte a conta de novo", connection.last_error

    other = connect_google!(users(:two))
    client = FakeGoogleClient.new
    client.error = GoogleCalendar::Error.new("Google respondeu: Backend Error")
    GoogleCalendar::Importer.call(other, now: @now, client: client)
    assert_not other.reload.needs_reconnect?
    assert_equal "Google respondeu: Backend Error", other.last_error
  end

  test "the recurring job imports every working connection of active users" do
    with_google_configured do
      ok = connect_google!(@user)
      connect_google!(users(:two), needs_reconnect: true)
      GoogleCalendar.client = FakeGoogleClient.new(pages: { nil => { "items" => [ google_event("x", "Evento", start: Date.current) ] } })

      assert_enqueued_jobs 1, only: GoogleCalendar::SyncJob do
        GoogleCalendar::SyncAllJob.perform_now
      end
      GoogleCalendar::SyncJob.perform_now(ok.id)
      assert_equal [ "Evento" ], @user.calendar_events.pluck(:title)

      GoogleCalendar::SyncJob.perform_now(0) # gone: nothing happens
    end

    assert_no_enqueued_jobs { GoogleCalendar::SyncAllJob.perform_now } # not configured
  end

  test "disconnecting or deleting the user removes the imported events" do
    connection = connect_google!(@user)
    GoogleCalendar::Importer.call(connection, now: @now,
      client: FakeGoogleClient.new(pages: { nil => { "items" => [ google_event("x", "Evento", start: Date.new(2026, 12, 10)) ] } }))
    assert_equal 1, CalendarEvent.count

    connection.destroy!
    assert_equal 0, CalendarEvent.count
  end
end
