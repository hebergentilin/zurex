class Role < ApplicationRecord
  SYSTEM_KEYS = %w[admin broker client].freeze

  has_many :role_permissions, dependent: :destroy
  has_many :permissions, through: :role_permissions
  has_many :users, dependent: :restrict_with_exception

  normalizes :key, with: ->(k) { k.strip.downcase }
  normalizes :name, with: ->(n) { n.strip }

  validates :key, presence: true, uniqueness: true
  validates :name, presence: true

  def permission_keys
    @permission_keys ||= permissions.pluck(:key).to_set
  end

  def reload(*args)
    @permission_keys = nil
    super
  end

  def self.fetch_or_sync!(role_key)
    found = find_by(key: role_key.to_s)
    return found if found

    Rbac::Synchronizer.call!
    find_by!(key: role_key.to_s)
  end
end
