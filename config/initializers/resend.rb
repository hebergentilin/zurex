# Transactional e-mail is sent through Resend (https://resend.com) from the verified domain zurex.com.br.
# The API key comes from the RESEND_API_KEY env var (Bitwarden → .kamal/secrets → container env).
# Without it, any delivery in production raises, so the failed job is visible in Solid Queue.
Resend.api_key = ENV["RESEND_API_KEY"].presence

Rails.application.config.after_initialize do
  # Transient Resend failures are retried; invalid requests (bad key, unverified domain) fail at once.
  ActionMailer::MailDeliveryJob.retry_on Resend::Error::RateLimitExceededError,
    Resend::Error::InternalServerError,
    wait: :polynomially_longer, attempts: 5
end
