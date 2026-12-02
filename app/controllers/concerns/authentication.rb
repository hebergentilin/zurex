module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :require_authentication
    helper_method :authenticated?
  end

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :require_authentication, **options
      skip_before_action :require_staff_access!, **options, raise: false
    end
  end

  private

  def authenticated?
    resume_session
  end

  def require_authentication
    resume_session || request_authentication
  end

  def resume_session
    Current.session ||= find_valid_session_by_cookie
  end

  def find_valid_session_by_cookie
    return nil unless cookies.signed[:session_id]

    found = Session.includes(user: :role).find_by(id: cookies.signed[:session_id])
    return nil unless found

    unless found.user.access_currently_valid?
      found.destroy
      cookies.delete(:session_id)
      flash[:alert] = "Seu acesso está inativo ou expirou."
      return nil
    end

    found
  end

  def request_authentication
    session[:return_to_after_authenticating] = request.url
    redirect_to new_session_path
  end

  def after_authentication_url(user = Current.user)
    saved = session.delete(:return_to_after_authenticating)
    if user&.portal_client?
      return saved if saved.present? && URI.parse(saved).path.start_with?("/portal")

      portal_root_url
    else
      saved || root_url
    end
  rescue URI::InvalidURIError
    user&.portal_client? ? portal_root_url : root_url
  end

  def start_new_session_for(user)
    user.sessions.create!(user_agent: request.user_agent, ip_address: request.remote_ip).tap do |new_session|
      Current.session = new_session
      cookies.signed.permanent[:session_id] = { value: new_session.id, httponly: true, same_site: :lax }
    end
  end

  def terminate_session
    Current.session&.destroy
    Current.session = nil
    cookies.delete(:session_id)
  end
end
