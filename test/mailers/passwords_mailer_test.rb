require "test_helper"

class PasswordsMailerTest < ActionMailer::TestCase
  test "reset e-mail is sent from zurex.com.br in Portuguese with a working reset link" do
    user = users(:one)
    mail = PasswordsMailer.reset(user)

    assert_equal [ user.email_address ], mail.to
    assert_equal [ "nao-responda@zurex.com.br" ], mail.from
    assert_equal "Zurex Vida <nao-responda@zurex.com.br>", mail[:from].value
    assert_equal "Redefinição de senha — Zurex Vida", mail.subject

    reset_url_pattern = %r{/passwords/[^/\s"]+/edit}
    assert_match "Olá, Gilbert Souza!", mail.text_part.decoded
    assert_match reset_url_pattern, mail.text_part.decoded
    assert_match "Criar nova senha", mail.html_part.decoded
    assert_match reset_url_pattern, mail.html_part.decoded

    token = mail.text_part.decoded[%r{/passwords/([^/\s]+)/edit}, 1]
    assert_equal user, User.find_by_password_reset_token(token)
  end

  test "Resend delivery method sends the reset e-mail through the Resend API" do
    sent = nil
    with_resend_api_key("re_test_key") do
      with_fake_resend_send(->(params, **) { sent = params; { id: "email_123" } }) do
        mail = PasswordsMailer.reset(users(:one))
        mail.delivery_method(Resend::Mailer, {})
        mail.deliver_now
        assert_equal "email_123", mail.message_id
      end
    end

    assert_equal "Zurex Vida <nao-responda@zurex.com.br>", sent[:from]
    assert_equal [ users(:one).email_address ], sent[:to]
    assert_equal "Redefinição de senha — Zurex Vida", sent[:subject]
    assert_match "Criar nova senha", sent[:html]
    assert_match "Olá, Gilbert Souza!", sent[:text]
  end

  test "Resend delivery refuses to run without an API key" do
    with_resend_api_key(nil) do
      mail = PasswordsMailer.reset(users(:one))
      assert_raises(Resend::Error) { mail.delivery_method(Resend::Mailer, {}) }
    end
  end

  private

  def with_resend_api_key(key)
    previous = Resend.api_key
    Resend.api_key = key
    yield
  ensure
    Resend.api_key = previous
  end

  def with_fake_resend_send(fake)
    original = Resend::Emails.method(:send)
    Resend::Emails.define_singleton_method(:send) { |params, **opts| fake.call(params, **opts) }
    yield
  ensure
    Resend::Emails.define_singleton_method(:send, original)
  end
end
