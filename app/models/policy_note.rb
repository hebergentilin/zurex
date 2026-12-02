class PolicyNote < ApplicationRecord
  KIND_LABELS = {
    "manual" => "Anotação",
    "payment" => "Pagamento",
    "status_change" => "Status",
    "whatsapp" => "WhatsApp"
  }.freeze

  belongs_to :policy, inverse_of: :policy_notes
  belongs_to :user

  enum :kind, {
    manual: "manual",
    payment: "payment",
    status_change: "status_change",
    whatsapp: "whatsapp"
  }, validate: true

  normalizes :body, with: ->(b) { b.strip }

  validates :body, presence: true

  def kind_label
    KIND_LABELS.fetch(kind, kind.to_s.humanize)
  end
end
