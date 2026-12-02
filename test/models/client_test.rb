require "test_helper"

class ClientTest < ActiveSupport::TestCase
  test "monetizes annual_income from numeric, decimal string, and BRL formatted string" do
    client = Client.new(user: users(:one), name: "Carlos Mendes")

    client.annual_income = 180_000.50
    assert_equal 18_000_050, client.annual_income_cents
    assert_equal BigDecimal("180000.5"), client.annual_income

    client.annual_income = "R$ 250.400,75"
    assert_equal 25_040_075, client.annual_income_cents

    client.annual_income = "abc"
    assert_equal 0, client.annual_income_cents

    client.annual_income = ""
    assert_equal 0, client.annual_income_cents
  end

  test "calculates age, next_birthday, days_until_birthday including leap year 29/02" do
    client = Client.new(user: users(:one), name: "Ana", birth_date: Date.new(1992, 2, 29))

    # On non-leap year 2026-02-25, next birthday falls on 2026-02-28 (3 days away)
    ref = Date.new(2026, 2, 25)
    assert_equal 33, client.age(ref)
    assert_equal Date.new(2026, 2, 28), client.next_birthday(ref)
    assert_equal 3, client.days_until_birthday(ref)

    # After birthday in 2027, rolls over to leap year 2028-02-29
    ref_after = Date.new(2027, 3, 1)
    assert_equal Date.new(2028, 2, 29), client.next_birthday(ref_after)
  end

  test "formats whatsapp_digits with Brazil country code 55" do
    client = Client.new(user: users(:one), name: "Pedro", phone: "(17) 99715-4189")
    assert_equal "5517997154189", client.whatsapp_digits

    client.phone = "+55 11 98888-7777"
    assert_equal "5511988887777", client.whatsapp_digits

    client.phone = ""
    assert_nil client.whatsapp_digits
  end
end
