module Tasks
  # Runs every few minutes (config/recurring.yml): e-mails each open task whose reminder time has
  # come, once. Editing the dates or the reminder schedules a new one.
  class SendRemindersJob < ApplicationJob
    queue_as :default

    def perform(now = Time.current)
      Task.reminders_due(now).includes(:user, :client, :policy, deal: %i[crm_stage client]).find_each do |task|
        next unless task.user.active?

        TaskMailer.reminder(task).deliver_later
        task.update_column(:reminded_at, now)
      end
    end
  end
end
