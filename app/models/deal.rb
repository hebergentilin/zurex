# A sales-funnel opportunity: an existing client or a lead (contact not yet registered)
# moving through the stages of the "Vendas" funnel.
class Deal < ApplicationRecord
  include Monetizable

  # How long won/lost deals stay visible on the board.
  CLOSED_VISIBLE_FOR = 30.days

  belongs_to :user
  belongs_to :crm_stage
  belongs_to :client, optional: true
  # Deleting an opportunity keeps its tasks, now internal ones.
  has_many :tasks, dependent: :nullify

  monetize_cents :estimated_premium

  normalizes :title, :contact_name, :product_interest, with: ->(v) { v.squish }
  normalizes :contact_email, with: ->(e) { e.strip.downcase }

  validates :title, presence: true, length: { maximum: 120 }
  validates :estimated_premium_cents, numericality: { greater_than_or_equal_to: 0 }
  validates :contact_email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
  validate :client_or_contact_present
  validate :client_belongs_to_owner
  validate :stage_in_sales_funnel

  before_validation :assign_first_stage, on: :create
  before_save :track_closing

  scope :on_board, ->(reference_time = Time.current) {
    where(closed_at: nil).or(where(closed_at: (reference_time - CLOSED_VISIBLE_FOR)..))
  }

  def display_name
    client&.name.presence || contact_name
  end

  def phone
    client&.phone.presence || contact_phone
  end

  def lead?
    client_id.nil?
  end

  def move_to!(stage)
    update!(crm_stage: stage)
  end

  private

  def assign_first_stage
    self.crm_stage ||= CrmPipeline.sales.first_stage
  end

  def track_closing
    return unless crm_stage

    if crm_stage.closed?
      self.closed_at ||= Time.current
    else
      self.closed_at = nil
    end
  end

  def client_or_contact_present
    return if client.present? || contact_name.present?

    errors.add(:contact_name, "informe o cliente ou o nome do contato")
  end

  def client_belongs_to_owner
    return if client.nil? || user.nil? || client.user_id == user_id

    errors.add(:client, "não pertence à sua carteira")
  end

  def stage_in_sales_funnel
    return if crm_stage.nil? || crm_stage.pipeline.sales?

    errors.add(:crm_stage, "não pertence ao Funil de Vendas")
  end
end
