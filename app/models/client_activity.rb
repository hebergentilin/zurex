class ClientActivity < ApplicationRecord
  KIND_LABELS = {
    "call" => "Ligação",
    "whatsapp" => "WhatsApp",
    "meeting" => "Reunião",
    "email" => "E-mail",
    "review" => "Revisão de Carteira",
    "post_sale" => "Pós-venda"
  }.freeze

  belongs_to :client, inverse_of: :activities
  belongs_to :user
  belongs_to :policy, optional: true

  enum :kind, {
    call: "call",
    whatsapp: "whatsapp",
    meeting: "meeting",
    email: "email",
    review: "review",
    post_sale: "post_sale"
  }, validate: true

  enum :status, {
    pending: "pending",
    completed: "completed"
  }, validate: true

  normalizes :title, with: ->(t) { t.strip }

  validates :title, presence: true

  scope :ordered_for_followup, -> {
    order(
      Arel.sql("CASE WHEN status = 'pending' THEN 0 ELSE 1 END ASC"),
      Arel.sql("due_on ASC NULLS LAST"),
      created_at: :desc
    )
  }
  scope :overdue_on, ->(date = Date.current) { pending.where("due_on < ?", date) }

  def kind_label
    KIND_LABELS.fetch(kind, kind.to_s.humanize)
  end

  def overdue?(reference_date = Date.current)
    pending? && due_on.present? && due_on < reference_date
  end

  def due_today?(reference_date = Date.current)
    pending? && due_on == reference_date
  end

  def toggle_completion!(reference_time = Time.current)
    if completed?
      update!(status: "pending", completed_at: nil)
    else
      update!(status: "completed", completed_at: reference_time)
    end
  end
end
