module Monetizable
  extend ActiveSupport::Concern

  class_methods do
    def monetize_cents(*attributes)
      attributes.each do |attr|
        cents_attr = :"#{attr}_cents"

        define_method(attr) do
          cents = public_send(cents_attr)
          return BigDecimal("0") if cents.nil?

          BigDecimal(cents.to_s) / 100
        end

        define_method(:"#{attr}=") do |raw_value|
          public_send(:"#{cents_attr}=", Monetizable.parse_to_cents(raw_value))
        end
      end
    end
  end

  def self.parse_to_cents(raw_value)
    return 0 if raw_value.nil?
    return (BigDecimal(raw_value.to_s) * 100).round if raw_value.is_a?(Numeric)

    str = raw_value.to_s.strip
    return 0 if str.empty?

    cleaned = str.gsub(/[^\d,.\-]/, "")
    return 0 if cleaned.empty? || cleaned == "-"

    normalized =
      if cleaned.include?(",")
        cleaned.delete(".").tr(",", ".")
      else
        cleaned
      end

    (BigDecimal(normalized) * 100).round
  rescue ArgumentError
    0
  end
end
