class Permission < ApplicationRecord
  has_many :role_permissions, dependent: :destroy
  has_many :roles, through: :role_permissions

  normalizes :key, with: ->(k) { k.strip.downcase }

  validates :key, presence: true, uniqueness: true
  validates :name, :category, presence: true
end
