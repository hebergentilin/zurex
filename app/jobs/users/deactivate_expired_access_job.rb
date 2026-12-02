module Users
  class DeactivateExpiredAccessJob < ApplicationJob
    queue_as :default

    def perform(reference_date = Date.current)
      expired_users = User.where(active: true).where("deactivates_on <= ?", reference_date)
      expired_users.find_each do |user|
        user.sessions.destroy_all
        user.update_column(:active, false)
      end
    end
  end
end
