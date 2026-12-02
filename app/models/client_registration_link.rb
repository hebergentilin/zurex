class ClientRegistrationLink < ApplicationRecord
  KINDS = {
    "individual_invite" => "Convite individual",
    "self_signup" => "Auto-cadastro de novo cliente"
  }.freeze

  belongs_to :user
  belongs_to :client, optional: true

  enum :kind, {
    individual_invite: "individual_invite",
    self_signup: "self_signup"
  }, validate: true

  before_validation :ensure_token, on: :create
  before_validation :apply_defaults, on: :create

  validates :token, presence: true, uniqueness: true
  validates :expires_at, presence: true
  validates :client, presence: true, if: :individual_invite?
  validates :max_uses, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true

  scope :recent, -> { order(created_at: :desc) }

  def kind_label
    KINDS.fetch(kind, kind.to_s.humanize)
  end

  def expired?(reference_time = Time.current)
    expires_at <= reference_time
  end

  def exhausted?
    max_uses.present? && uses_count >= max_uses
  end

  def usable?(reference_time = Time.current)
    return false unless active?
    return false if expired?(reference_time)
    return false if exhausted?
    return false if individual_invite? && client&.portal_user.present?

    true
  end

  def status_label(reference_time = Time.current)
    return "Revogado" unless active?
    return "Já ativado" if individual_invite? && client&.portal_user.present?
    return "Limite atingido" if exhausted?
    return "Expirado" if expired?(reference_time)

    "Ativo"
  end

  def register_usage!(reference_time = Time.current)
    attrs = {
      uses_count: uses_count + 1,
      last_used_at: reference_time
    }
    attrs[:active] = false if max_uses.present? && (uses_count + 1) >= max_uses
    update!(attrs)
  end

  private

  def ensure_token
    self.token ||= SecureRandom.urlsafe_base64(24)
  end

  def apply_defaults
    self.kind = client_id.present? ? "individual_invite" : "self_signup" if kind.blank?
    self.expires_at ||= 7.days.from_now
    self.max_uses = 1 if individual_invite? && max_uses.nil?
  end
end
