class ApplicationMailer < ActionMailer::Base
  # zurex.com.br must stay verified in Resend for this sender to be accepted.
  default from: ENV.fetch("MAIL_FROM", "Zurex Vida <nao-responda@zurex.com.br>")
  layout "mailer"
end
