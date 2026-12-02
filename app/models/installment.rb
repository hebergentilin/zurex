class Installment < ApplicationRecord
  include Monetizable

  STATUS_LABELS = {
    "pending" => "Pendente",
    "paid" => "Paga",
    "overdue" => "Em atraso",
    "cancelled" => "Cancelada"
  }.freeze

  belongs_to :policy, inverse_of: :installments

  enum :status, {
    pending: "pending",
    paid: "paid",
    overdue: "overdue",
    cancelled: "cancelled"
  }, validate: true

  monetize_cents :amount

  validates :number, numericality: { only_integer: true, greater_than: 0 }
  validates :due_date, presence: true
  validates :amount_cents, numericality: { greater_than_or_equal_to: 0 }

  scope :chronological, -> { order(:due_date, :number) }
  scope :unpaid, -> { where(status: %w[pending overdue]) }

  def status_label
    STATUS_LABELS.fetch(status, status.to_s.humanize)
  end

  def days_overdue(reference_date = Date.current)
    return 0 if paid? || cancelled? || due_date >= reference_date

    (reference_date - due_date).to_i
  end
end
