class Client < ApplicationRecord
  include Monetizable

  belongs_to :user
  has_many :policies, dependent: :destroy
  has_one :portal_user, class_name: "User", foreign_key: :client_id, dependent: :destroy, inverse_of: :client_profile
  has_many :tasks, dependent: :destroy, inverse_of: :client
  has_many :registration_links, class_name: "ClientRegistrationLink", dependent: :destroy
  # Deals outlive the client record: they go back to being leads under the client's name.
  has_many :deals, dependent: nil

  before_destroy :turn_deals_into_leads

  monetize_cents :annual_income

  normalizes :name, with: ->(n) { n.strip }
  normalizes :email, with: ->(e) { e.strip.downcase.presence }

  validates :name, presence: true
  validates :annual_income_cents, numericality: { greater_than_or_equal_to: 0 }

  def first_name
    name.to_s.split.first.to_s
  end

  def portal_access_active?(reference_date = Date.current)
    portal_user.present? && portal_user.access_currently_valid?(reference_date)
  end

  def shared_policies
    policies.where(shared_with_client: true).where.not(status: "cancelled")
  end

  def age(reference_date = Date.current)
    return nil unless birth_date

    years = reference_date.year - birth_date.year
    had_birthday = (reference_date.month > birth_date.month) ||
                   (reference_date.month == birth_date.month && reference_date.day >= birth_date.day)
    had_birthday ? years : years - 1
  end

  def next_birthday(reference_date = Date.current)
    return nil unless birth_date

    candidate = birthday_in_year(reference_date.year)
    candidate < reference_date ? birthday_in_year(reference_date.year + 1) : candidate
  end

  def days_until_birthday(reference_date = Date.current)
    upcoming = next_birthday(reference_date)
    upcoming ? (upcoming - reference_date).to_i : nil
  end

  def whatsapp_digits
    digits = phone.to_s.gsub(/\D/, "")
    return nil if digits.blank?
    return digits if digits.start_with?("55") && digits.length >= 12

    "55#{digits}"
  end

  private

  def turn_deals_into_leads
    deals.update_all([
      "contact_name = COALESCE(NULLIF(contact_name, ''), ?), contact_phone = COALESCE(NULLIF(contact_phone, ''), ?), " \
      "contact_email = COALESCE(NULLIF(contact_email, ''), ?), client_id = NULL, updated_at = ?",
      name, phone, email, Time.current
    ])
  end

  def birthday_in_year(year)
    if Date.valid_date?(year, birth_date.month, birth_date.day)
      Date.new(year, birth_date.month, birth_date.day)
    else
      Date.new(year, 2, 28)
    end
  end
end
