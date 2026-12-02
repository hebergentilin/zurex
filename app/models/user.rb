class User < ApplicationRecord
  THEMES = %w[system light dark].freeze

  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :clients, dependent: :destroy
  has_many :policies, dependent: :destroy
  has_many :policy_notes, dependent: :destroy

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  normalizes :name, with: ->(n) { n.strip }

  validates :name, presence: true
  validates :email_address, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :first_year_commission_rate, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }
  validates :renewal_commission_rate, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }
  validates :protection_gap_multiple, numericality: { greater_than_or_equal_to: 1, less_than_or_equal_to: 50 }
  validates :theme_preference, inclusion: { in: THEMES }
end
