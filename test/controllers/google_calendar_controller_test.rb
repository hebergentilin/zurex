require "test_helper"

class GoogleCalendarControllerTest < ActionDispatch::IntegrationTest
  include GoogleCalendarTestHelper
  include ActiveJob::TestHelper

  setup do
    @user = users(:one)
    sign_in_as @user
  end

  def start_connection
    post google_calendar_connect_path
    assert_response :see_other
    location = URI(response.location)
    assert_equal "accounts.google.com", location.host
    URI.decode_www_form(location.query).to_h
  end

  test "connecting goes to Google and back, stores the tokens and imports in the background" do
    with_google_configured do
      GoogleCalendar.client = FakeGoogleClient.new
      params = start_connection
      assert_equal google_calendar_callback_url, params["redirect_uri"]
      assert_equal @user.email_address, params["login_hint"]

      assert_enqueued_with(job: GoogleCalendar::SyncJob) do
        get google_calendar_callback_path(code: "code-1", state: params["state"])
      end
      assert_redirected_to profile_path(anchor: "google_calendar")
      assert_match "Google Agenda conectado (corretor@gmail.com)", flash[:notice]

      connection = @user.reload.google_calendar_connection
      assert_equal [ "corretor@gmail.com", "access-1", "refresh-1", false ],
        [ connection.google_email, connection.access_token, connection.refresh_token, connection.needs_reconnect ]

      # The state is single use.
      get google_calendar_callback_path(code: "code-1", state: params["state"])
      assert_match "Não foi possível confirmar", flash[:alert]
    end
  end

  test "a wrong state, a cancelled consent or a missing calendar permission do not connect" do
    with_google_configured do
      fake = FakeGoogleClient.new
      GoogleCalendar.client = fake

      start_connection
      get google_calendar_callback_path(code: "x", state: "forged")
      assert_match "Não foi possível confirmar", flash[:alert]

      start_connection
      get google_calendar_callback_path(error: "access_denied")
      assert_match "cancelada", flash[:alert]

      fake.token = fake.token.with(scopes: [ "openid", "email" ])
      params = start_connection
      get google_calendar_callback_path(code: "x", state: params["state"])
      assert_match "marque a permissão", flash[:alert]

      fake.token = fake.token.with(scopes: [ GoogleCalendar::SCOPE ], refresh_token: nil)
      params = start_connection
      get google_calendar_callback_path(code: "x", state: params["state"])
      assert_match "acesso contínuo", flash[:alert]

      fake.error = GoogleCalendar::Error.new("Google respondeu: invalid_request")
      params = start_connection
      get google_calendar_callback_path(code: "x", state: params["state"])
      assert_match "Não foi possível conectar ao Google: Google respondeu: invalid_request", flash[:alert]

      assert_nil @user.reload.google_calendar_connection
    end
  end

  test "reconnecting keeps the stored refresh token when Google does not send a new one" do
    with_google_configured do
      connect_google!(@user, refresh_token: "old-refresh", needs_reconnect: true, last_error: "recusou")
      fake = FakeGoogleClient.new
      fake.token = fake.token.with(refresh_token: nil, access_token: "access-2")
      GoogleCalendar.client = fake

      params = start_connection
      get google_calendar_callback_path(code: "x", state: params["state"])
      connection = @user.reload.google_calendar_connection
      assert_equal [ "access-2", "old-refresh", false, nil ],
        [ connection.access_token, connection.refresh_token, connection.needs_reconnect, connection.last_error ]
    end
  end

  test "without credentials the integration says it is not configured" do
    post google_calendar_connect_path
    assert_redirected_to profile_path(anchor: "google_calendar")
    assert_match "ainda não foi configurada", flash[:alert]

    get profile_path
    assert_select "#google_calendar", text: /faltam as credenciais do Google/
    assert_select "#google_calendar form", count: 0
  end

  test "profile shows how to connect, then the connection with import and disconnect" do
    with_google_configured do
      get profile_path
      assert_select "#google_calendar form[action=?][data-turbo=false] button", google_calendar_connect_path, text: "Conectar Google Agenda"

      connect_google!(@user, last_synced_at: 2.hours.ago)
      get profile_path
      assert_select "#google_calendar" do
        assert_select "strong", "corretor@gmail.com"
        assert_select "p", text: /Última importação há cerca de 2 horas · 0 eventos/
        assert_select "form[action=?] button", google_calendar_sync_path, text: "Importar agora"
        assert_select "form[action=?] button", google_calendar_disconnect_path, text: "Desconectar"
      end

      @user.google_calendar_connection.update!(needs_reconnect: true, last_error: "O Google recusou o acesso. Conecte a conta de novo.")
      get profile_path
      assert_select "#google_calendar [role=alert]", /recusou/
      assert_select "#google_calendar button", text: "Conectar de novo"
    end
  end

  test "importing now runs right away and goes back to the page" do
    with_google_configured do
      connect_google!(@user)
      GoogleCalendar.client = FakeGoogleClient.new(pages: { nil => { "items" => [ google_event("x", "Evento", start: Date.current) ] } })

      post google_calendar_sync_path(return_to: tasks_path(view: "calendar"))
      assert_redirected_to tasks_path(view: "calendar")
      assert_equal "Google Agenda importado: 1 evento.", flash[:notice]

      GoogleCalendar.client.error = GoogleCalendar::Error.new("Google respondeu: Backend Error")
      post google_calendar_sync_path(return_to: "//evil.example")
      assert_redirected_to profile_path(anchor: "google_calendar")
      assert_equal "Google respondeu: Backend Error", flash[:alert]
    end

    @user.google_calendar_connection.destroy!
    post google_calendar_sync_path
    assert_match "Conecte o Google Agenda primeiro", flash[:alert]
  end

  test "disconnecting revokes the grant and removes the events" do
    with_google_configured do
      connection = connect_google!(@user)
      connection.events.create!(user: @user, google_event_id: "x", title: "Evento", start_on: Date.current, end_on: Date.current, all_day: true)
      fake = FakeGoogleClient.new
      GoogleCalendar.client = fake

      delete google_calendar_disconnect_path
      assert_redirected_to profile_path(anchor: "google_calendar")
      assert_equal "refresh-1", fake.revoked
      assert_nil @user.reload.google_calendar_connection
      assert_equal 0, CalendarEvent.count
    end
  end

  test "the Agenda shows Google events read-only, with a switch to hide them" do
    with_google_configured do
      connection = connect_google!(@user, last_synced_at: 5.minutes.ago)
      today = Date.current
      connection.events.create!(user: @user, google_event_id: "a", title: "Dentista", start_on: today, end_on: today,
        starts_at: today.in_time_zone.change(hour: 17, min: 30), ends_at: today.in_time_zone.change(hour: 18, min: 30),
        location: "Rua A, 10", html_link: "https://www.google.com/calendar/event?eid=a")
      connection.events.create!(user: users(:two), google_calendar_connection: connect_google!(users(:two)),
        google_event_id: "b", title: "Evento de outro corretor", start_on: today, end_on: today, all_day: true)

      get tasks_path(view: "calendar")
      assert_select "a#agenda_day_#{today.iso8601} span", text: "17:30 Dentista"
      assert_select "#agenda_day_panel" do
        assert_select "p", text: /1 evento do Google/
        assert_select "a[href=?][target=_blank][rel~=noopener]", "https://www.google.com/calendar/event?eid=a", text: "Dentista"
        assert_select "p", text: /Local\s+Rua A, 10/
        assert_select "p", text: /17:30–18:30 · Google Agenda, só leitura/
      end
      assert_select "a[role=switch][aria-checked=true]", text: /Eventos do Google Agenda/
      assert_select "button", text: /Google importado há 5 minutos/
      assert_select "body", text: /Evento de outro corretor/, count: 0

      get tasks_path(view: "calendar", google: "0")
      assert_select "a[role=switch][aria-checked=false]"
      assert_select "#agenda_day_panel", text: /Dentista/, count: 0

      get tasks_path(view: "calendar") # the choice is remembered
      assert_select "#agenda_day_panel", text: /Dentista/, count: 0
    end
  end

  test "the Agenda offers to connect Google when it is configured" do
    with_google_configured do
      get tasks_path(view: "calendar")
      assert_select "a[href=?]", profile_path(anchor: "google_calendar"), text: "Conectar Google Agenda"
    end

    get tasks_path(view: "calendar")
    assert_select "a", text: "Conectar Google Agenda", count: 0
  end
end
