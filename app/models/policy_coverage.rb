class PolicyCoverage < ApplicationRecord
  self.table_name = "coverages"

  include Monetizable

  SUGGESTED_NAMES = [
    "Morte Qualquer Causa",
    "Morte Acidental",
    "IPA - Invalidez Permanente por Acidente",
    "IFPD - Invalidez Funcional por Doença",
    "Doenças Graves",
    "DIT - Diária por Incapacidade Temporária",
    "Assistência Funeral Familiar",
    "Majoração Médica"
  ].freeze

  belongs_to :policy, inverse_of: :coverages

  monetize_cents :insured_amount

  normalizes :name, with: ->(n) { n.strip }

  validates :name, presence: true
  validates :insured_amount_cents, numericality: { greater_than_or_equal_to: 0 }
end
