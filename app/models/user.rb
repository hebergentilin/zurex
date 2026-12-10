class User < ApplicationRecord
  THEMES = %w[system light dark].freeze
  MINIMUM_PASSWORD_LENGTH = 6

  has_secure_password

  belongs_to :role
  belongs_to :client_profile, class_name: "Client", foreign_key: :client_id, optional: true, inverse_of: :portal_user

  has_many :sessions, dependent: :destroy
  has_many :clients, dependent: :destroy
  has_many :policies, dependent: :destroy
  has_many :policy_notes, dependent: :destroy
  has_many :tasks, dependent: :destroy
  has_one :google_calendar_connection, dependent: :destroy
  has_many :calendar_events, dependent: :delete_all
  has_many :deals, dependent: :destroy
  has_many :client_registration_links, dependent: :destroy

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  normalizes :name, with: ->(n) { n.strip }

  before_validation :assign_default_role

  validates :name, presence: true
  validates :email_address, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :client_id, uniqueness: true, allow_nil: true
  validates :client_profile, presence: true, if: :portal_client?
  validates :first_year_commission_rate, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }
  validates :renewal_commission_rate, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }
  validates :protection_gap_multiple, numericality: { greater_than_or_equal_to: 1, less_than_or_equal_to: 50 }
  validates :theme_preference, inclusion: { in: THEMES }
  validates :password, length: { minimum: MINIMUM_PASSWORD_LENGTH }, allow_nil: true

  def role_key
    role&.key.to_s
  end

  def admin?
    role_key == "admin"
  end

  def broker?
    role_key == "broker"
  end

  def portal_client?
    role_key == "client"
  end

  def staff?
    !portal_client?
  end

  def access_expired?(reference_date = Date.current)
    deactivates_on.present? && reference_date >= deactivates_on
  end

  def access_currently_valid?(reference_date = Date.current)
    active? && !access_expired?(reference_date)
  end

  def access_status_label(reference_date = Date.current)
    return "Desativado por data (#{I18n.l(deactivates_on)})" if active? && access_expired?(reference_date)
    return "Inativo" unless active?
    return "Ativo até #{I18n.l(deactivates_on - 1.day)}" if deactivates_on.present?

    "Ativo"
  end

  # Business records that would be destroyed with this user (associations cascade). A user with any of them
  # must be deactivated instead of deleted, so real portfolio data is never lost by removing a login.
  def deletion_blockers
    {
      "cliente(s)" => clients.count,
      "apólice(s)" => policies.count,
      "nota(s) de apólice" => policy_notes.count,
      "tarefa(s) da Agenda" => tasks.count,
      "oportunidade(s) de venda" => deals.count
    }.filter_map { |label, count| "#{count} #{label}" if count.positive? }
  end

  def deletable?
    deletion_blockers.empty?
  end

  def can?(permission_key, reference_date: Date.current)
    return false unless access_currently_valid?(reference_date)
    return false unless role

    role.permission_keys.include?(permission_key.to_s)
  end

  private

  def assign_default_role
    return if role.present?

    default_key = client_id.present? ? "client" : "broker"
    self.role = Role.fetch_or_sync!(default_key)
  end
end
