# Keys for Active Record encryption (Google tokens). Taken from credentials when present
# (active_record_encryption.*), otherwise derived from secret_key_base, which every environment has.
# Rotating secret_key_base without credentials keys makes stored tokens unreadable: users then
# reconnect their Google account.
Rails.application.config.after_initialize do
  encryption = ActiveRecord::Encryption.config
  credentials = Rails.application.credentials.active_record_encryption || {}
  generator = Rails.application.key_generator

  encryption.primary_key = credentials[:primary_key] || generator.generate_key("active_record_encryption/primary_key", 32).unpack1("H*")
  encryption.deterministic_key = credentials[:deterministic_key] || generator.generate_key("active_record_encryption/deterministic_key", 32).unpack1("H*")
  encryption.key_derivation_salt = credentials[:key_derivation_salt] || generator.generate_key("active_record_encryption/key_derivation_salt", 32).unpack1("H*")
end
