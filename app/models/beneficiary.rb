class Beneficiary < ApplicationRecord
  RELATIONSHIPS = [
    "Cônjuge",
    "Filho(a)",
    "Pai/Mãe",
    "Companheiro(a)",
    "Irmão(ã)",
    "Sócio(a)",
    "Outro"
  ].freeze

  belongs_to :policy, inverse_of: :beneficiaries

  normalizes :name, with: ->(n) { n.strip }

  validates :name, presence: true
  validates :relationship, presence: true
  validates :percentage, numericality: { greater_than: 0, less_than_or_equal_to: 100 }
end
