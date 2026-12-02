require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "normalizes email and name and validates defaults" do
    user = User.new(
      name: "  João Corretor  ",
      email_address: "  JOAO@Zurex.com.br ",
      password: "secret",
      password_confirmation: "secret"
    )
    assert user.valid?
    assert_equal "João Corretor", user.name
    assert_equal "joao@zurex.com.br", user.email_address
    assert_equal 50.0, user.first_year_commission_rate.to_f
    assert_equal 5.0, user.renewal_commission_rate.to_f
    assert_equal 10.0, user.protection_gap_multiple.to_f
  end

  test "rejects invalid commission rates, protection multiple, and theme" do
    user = users(:one)
    user.first_year_commission_rate = 120
    assert_not user.valid?

    user.first_year_commission_rate = 50
    user.protection_gap_multiple = 0
    assert_not user.valid?

    user.protection_gap_multiple = 10
    user.theme_preference = "neon"
    assert_not user.valid?
  end
end
