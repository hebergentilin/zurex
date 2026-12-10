# Connects the signed-in user's Google account (read-only access to their calendars), imports on
# demand and disconnects. The connection itself is listed in "Meu perfil".
class GoogleCalendarController < ApplicationController
  STATE_SESSION_KEY = :google_oauth_state

  before_action -> { require_permission!("activities.manage") }
  before_action :require_configuration, only: %i[connect callback]

  def connect
    state = SecureRandom.urlsafe_base64(32)
    session[STATE_SESSION_KEY] = state
    redirect_to GoogleCalendar.client.authorization_url(redirect_uri: google_calendar_callback_url, state: state, login_hint: current_user.email_address),
      allow_other_host: true, status: :see_other
  end

  def callback
    expected_state = session.delete(STATE_SESSION_KEY)

    if params[:error].present?
      return back_to_profile(alert: "A conexão com o Google foi cancelada.")
    end
    unless expected_state.present? && ActiveSupport::SecurityUtils.secure_compare(expected_state, params[:state].to_s)
      return back_to_profile(alert: "Não foi possível confirmar a conexão com o Google. Tente de novo.")
    end

    token = GoogleCalendar.client.exchange_code(params[:code].to_s, redirect_uri: google_calendar_callback_url)
    unless token.scopes.include?(GoogleCalendar::SCOPE)
      return back_to_profile(alert: "Para importar a agenda, marque a permissão de ver os seus calendários no Google.")
    end

    connection = current_user.google_calendar_connection || current_user.build_google_calendar_connection
    refresh_token = token.refresh_token.presence || connection.refresh_token
    return back_to_profile(alert: "O Google não enviou a autorização de acesso contínuo. Tente conectar de novo.") if refresh_token.blank?

    connection.update!(
      google_email: token.email,
      access_token: token.access_token,
      access_token_expires_at: token.expires_at,
      refresh_token: refresh_token,
      needs_reconnect: false,
      last_error: nil
    )
    GoogleCalendar::SyncJob.perform_later(connection.id)
    back_to_profile(notice: "Google Agenda conectado#{" (#{token.email})" if token.email}. Os eventos estão sendo importados.")
  rescue GoogleCalendar::Error => e
    back_to_profile(alert: "Não foi possível conectar ao Google: #{e.message}")
  end

  # "Importar agora": runs the import right away, so the page shows the result.
  def sync
    connection = current_user.google_calendar_connection
    return back_to_profile(alert: "Conecte o Google Agenda primeiro.") unless connection

    result = GoogleCalendar::Importer.call(connection)
    flash_key, message = result.ok? ? [ :notice, "Google Agenda importado: #{result.imported} #{result.imported == 1 ? 'evento' : 'eventos'}." ] : [ :alert, result.error ]
    redirect_to safe_return_path, flash_key => message, status: :see_other
  end

  def destroy
    if (connection = current_user.google_calendar_connection)
      GoogleCalendar.client.revoke(connection.refresh_token)
      connection.destroy!
    end
    back_to_profile(notice: "Google Agenda desconectado. Os eventos importados foram removidos do app.")
  end

  private

  def require_configuration
    return if GoogleCalendar.configured?

    back_to_profile(alert: "A integração com o Google ainda não foi configurada neste servidor.")
  end

  def back_to_profile(flash_messages)
    redirect_to profile_path(anchor: "google_calendar"), status: :see_other, **flash_messages
  end

  def safe_return_path
    target = params[:return_to].to_s
    target.start_with?("/") && !target.start_with?("//") ? target : profile_path(anchor: "google_calendar")
  end
end
