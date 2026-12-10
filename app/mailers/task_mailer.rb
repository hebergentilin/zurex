class TaskMailer < ApplicationMailer
  def reminder(task)
    @task = task
    @user = task.user
    mail to: @user.email_address, subject: "Lembrete: #{task.title} · #{reminder_when(task)}"
  end

  private

  def reminder_when(task)
    when_text = task.calendar_on == Date.current ? "hoje" : I18n.l(task.calendar_on, format: "%d/%m")
    task.all_day? ? when_text : "#{when_text} às #{task.time_label}"
  end
end
