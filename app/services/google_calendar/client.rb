require "net/http"

module GoogleCalendar
  # The few Google endpoints the import needs: OAuth (authorize, token, revoke) and events.list.
  # `transport` performs the HTTP request (Net::HTTP by default); tests pass a fake one.
  class Client
    AUTHORIZE_URL = "https://accounts.google.com/o/oauth2/v2/auth".freeze
    TOKEN_URL = "https://oauth2.googleapis.com/token".freeze
    REVOKE_URL = "https://oauth2.googleapis.com/revoke".freeze
    EVENTS_URL = "https://www.googleapis.com/calendar/v3/calendars/%s/events".freeze

    Token = Data.define(:access_token, :refresh_token, :expires_at, :email, :scopes)

    def initialize(transport: nil)
      @transport = transport || method(:net_http)
    end

    def authorization_url(redirect_uri:, state:, login_hint: nil)
      params = {
        client_id: GoogleCalendar.client_id,
        redirect_uri: redirect_uri,
        response_type: "code",
        scope: [ "openid", "email", SCOPE ].join(" "),
        access_type: "offline",
        prompt: "consent",
        include_granted_scopes: "true",
        state: state,
        login_hint: login_hint
      }.compact
      "#{AUTHORIZE_URL}?#{URI.encode_www_form(params)}"
    end

    def exchange_code(code, redirect_uri:)
      token_from post_form(TOKEN_URL, code: code, redirect_uri: redirect_uri, grant_type: "authorization_code")
    end

    def refresh(refresh_token)
      token_from post_form(TOKEN_URL, refresh_token: refresh_token, grant_type: "refresh_token")
    end

    # Best effort: a token Google no longer knows is already revoked.
    def revoke(token)
      request = Net::HTTP::Post.new(URI(REVOKE_URL))
      request.set_form_data(token: token)
      @transport.call(URI(REVOKE_URL), request)
      true
    rescue StandardError
      false
    end

    # One page of events; singleEvents expands recurring events into their occurrences.
    def list_events(access_token, calendar_id:, time_min:, time_max:, page_token: nil)
      uri = URI(format(EVENTS_URL, ERB::Util.url_encode(calendar_id)))
      uri.query = URI.encode_www_form({
        timeMin: time_min.iso8601,
        timeMax: time_max.iso8601,
        singleEvents: "true",
        orderBy: "startTime",
        maxResults: 250,
        pageToken: page_token,
        fields: "items(id,status,summary,location,start,end,htmlLink),nextPageToken"
      }.compact)
      request = Net::HTTP::Get.new(uri)
      request["Authorization"] = "Bearer #{access_token}"
      parse(@transport.call(uri, request))
    end

    private

    def post_form(url, params)
      uri = URI(url)
      request = Net::HTTP::Post.new(uri)
      request.set_form_data(params.merge(client_id: GoogleCalendar.client_id, client_secret: GoogleCalendar.client_secret))
      parse(@transport.call(uri, request))
    end

    def parse(response)
      body = JSON.parse(response.body.presence || "{}")
      return body if response.code.to_i.between?(200, 299)

      message = body["error_description"].presence || body.dig("error", "message").presence || body["error"].presence || "HTTP #{response.code}"
      if response.code.to_i == 401 || body["error"] == "invalid_grant"
        raise AuthorizationError, message.to_s
      end

      raise Error, "Google respondeu: #{message}"
    rescue JSON::ParserError
      raise Error, "Google respondeu HTTP #{response.code} sem JSON."
    end

    def token_from(body)
      Token.new(
        access_token: body.fetch("access_token"),
        refresh_token: body["refresh_token"],
        expires_at: Time.current + body.fetch("expires_in", 3600).to_i.seconds,
        email: email_from_id_token(body["id_token"]),
        scopes: body["scope"].to_s.split
      )
    rescue KeyError
      raise Error, "Resposta do Google sem token de acesso."
    end

    # The id_token comes straight from Google's token endpoint over TLS, so its payload is read
    # without checking the signature (OpenID Connect Core, 3.1.3.7).
    def email_from_id_token(id_token)
      return if id_token.blank?

      payload = id_token.split(".")[1].to_s
      JSON.parse(Base64.urlsafe_decode64(payload + "=" * (-payload.length % 4)))["email"]
    rescue ArgumentError, JSON::ParserError
      nil
    end

    def net_http(uri, request)
      Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https", open_timeout: 5, read_timeout: 20) do |http|
        http.request(request)
      end
    rescue SocketError, Timeout::Error, SystemCallError, OpenSSL::SSL::SSLError => e
      raise Error, "Sem conexão com o Google (#{e.class.name.demodulize})."
    end
  end
end
