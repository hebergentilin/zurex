class Policy < ApplicationRecord
  include Monetizable

  STATUS_LABELS = {
    "proposal" => "Proposta",
    "active" => "Vigente",
    "overdue" => "Em atraso",
    "expired" => "Vencida",
    "cancelled" => "Cancelada"
  }.freeze

  FREQUENCY_LABELS = {
    "monthly" => "Mensal",
    "quarterly" => "Trimestral",
    "semiannual" => "Semestral",
    "annual" => "Anual"
  }.freeze

  FREQUENCY_MONTHS = {
    "monthly" => 1,
    "quarterly" => 3,
    "semiannual" => 6,
    "annual" => 12
  }.freeze

  INSTALLMENTS_PER_YEAR = {
    "monthly" => 12,
    "quarterly" => 4,
    "semiannual" => 2,
    "annual" => 1
  }.freeze

  ANNIVERSARY_STAGES = {
    "upcoming" => "Próximos Aniversários",
    "analyzing" => "Em Análise",
    "contacted" => "Contato Feito",
    "proposal" => "Revisão / Proposta",
    "completed" => "Concluído"
  }.freeze

  SUGGESTED_INSURERS = [
    "Prudential",
    "Porto Seguro",
    "Icatu",
    "MAG Seguros",
    "MetLife",
    "Azos",
    "Omint",
    "SulAmérica",
    "Bradesco Vida e Previdência",
    "Tokio Marine"
  ].freeze

  belongs_to :user
  belongs_to :client

  has_many :beneficiaries, -> { order(:id) }, dependent: :destroy, inverse_of: :policy
  has_many :coverages, -> { order(:id) }, class_name: "PolicyCoverage", dependent: :destroy, inverse_of: :policy
  has_many :installments, -> { order(:number) }, dependent: :destroy, inverse_of: :policy
  has_many :policy_notes, -> { order(created_at: :desc, id: :desc) }, dependent: :destroy, inverse_of: :policy

  accepts_nested_attributes_for :client, update_only: true
  accepts_nested_attributes_for :beneficiaries,
    allow_destroy: true,
    reject_if: proc { |attrs| attrs["name"].blank? && attrs["percentage"].blank? }
  accepts_nested_attributes_for :coverages,
    allow_destroy: true,
    reject_if: proc { |attrs| attrs["name"].blank? }

  enum :status, {
    proposal: "proposal",
    active: "active",
    overdue: "overdue",
    expired: "expired",
    cancelled: "cancelled"
  }, validate: true

  enum :payment_frequency, {
    monthly: "monthly",
    quarterly: "quarterly",
    semiannual: "semiannual",
    annual: "annual"
  }, validate: true

  enum :anniversary_stage, {
    upcoming: "upcoming",
    analyzing: "analyzing",
    contacted: "contacted",
    proposal: "proposal",
    completed: "completed"
  }, prefix: :anniversary, validate: true

  monetize_cents :coverage_amount, :installment_amount

  before_validation :assign_client_owner
  before_validation :apply_date_defaults

  validates :insurer, :product_name, presence: true
  validates :coverage_amount_cents, numericality: { greater_than_or_equal_to: 0 }
  validates :installment_amount_cents, numericality: { greater_than_or_equal_to: 0 }
  validates :commission_rate_override,
    numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 },
    allow_nil: true
  validates :health_score, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }
  validates :effective_from, presence: true, if: -> { active? || overdue? || expired? }
  validate :effective_until_not_before_effective_from

  scope :under_protection, -> { where(status: %w[active overdue]) }
  scope :operational, -> { where.not(status: "cancelled") }
  scope :shared_for_portal, -> { where(shared_with_client: true).where.not(status: "cancelled") }

  def status_label
    STATUS_LABELS.fetch(status, status.to_s.humanize)
  end

  def frequency_label
    FREQUENCY_LABELS.fetch(payment_frequency, payment_frequency.to_s.humanize)
  end

  def anniversary_stage_label
    ANNIVERSARY_STAGES.fetch(anniversary_stage, anniversary_stage.to_s.humanize)
  end

  def under_protection?
    active? || overdue?
  end

  def installments_per_year
    INSTALLMENTS_PER_YEAR.fetch(payment_frequency, 12)
  end

  def frequency_months
    FREQUENCY_MONTHS.fetch(payment_frequency, 1)
  end

  def annualized_premium_cents
    installment_amount_cents.to_i * installments_per_year
  end

  def effective_commission_rate
    return commission_rate_override.to_d if commission_rate_override.present?
    return BigDecimal("0") unless user

    is_renewal? ? user.renewal_commission_rate.to_d : user.first_year_commission_rate.to_d
  end

  def estimated_annual_commission_cents
    ((BigDecimal(annualized_premium_cents.to_s) * effective_commission_rate) / 100).round
  end

  def active_beneficiaries
    beneficiaries.reject(&:marked_for_destruction?)
  end

  def active_coverages
    coverages.reject(&:marked_for_destruction?)
  end

  def beneficiaries_percentage_sum
    active_beneficiaries.sum(BigDecimal("0")) { |b| b.percentage.to_d }
  end

  def beneficiaries_consistent?
    active_beneficiaries.any? && (beneficiaries_percentage_sum - BigDecimal("100")).abs < BigDecimal("0.01")
  end

  def proposal_age_days(reference_date = Date.current)
    return 0 unless proposal? && proposal_submitted_at.present?

    [ (reference_date - proposal_submitted_at).to_i, 0 ].max
  end

  def stalled_proposal?(reference_date = Date.current)
    proposal? && proposal_age_days(reference_date) >= 15
  end

  def next_anniversary(reference_date = Date.current)
    return nil unless effective_from.present?

    base_year = [ reference_date.year, effective_from.year + 1 ].max
    candidate = safe_date_in_year(effective_from, base_year)
    candidate < reference_date ? safe_date_in_year(effective_from, base_year + 1) : candidate
  end

  def days_until_anniversary(reference_date = Date.current)
    upcoming = next_anniversary(reference_date)
    upcoming ? (upcoming - reference_date).to_i : nil
  end

  def days_until_expiration(reference_date = Date.current)
    return nil unless effective_until.present?

    (effective_until - reference_date).to_i
  end

  def move_anniversary_stage!(new_stage, actor: user, reference_date: Date.current)
    target_year = next_anniversary(reference_date)&.year || reference_date.year
    update!(
      anniversary_stage: new_stage,
      anniversary_target_year: target_year,
      anniversary_stage_updated_at: Time.current
    )
    if actor
      policy_notes.create!(
        user: actor,
        kind: "status_change",
        body: "Kanban de Aniversário movido para \"#{anniversary_stage_label}\"."
      )
    end
  end

  def recalculate_health_score!(reference_date = Date.current)
    result = Policies::HealthScoreCalculator.call(self, reference_date: reference_date)
    update_column(:health_score, result.score) if persisted? && health_score != result.score
    self.health_score = result.score
    result
  end

  private

  def assign_client_owner
    client.user ||= user if client && user
  end

  def apply_date_defaults
    if proposal?
      self.proposal_submitted_at ||= Date.current
    elsif effective_from.present? && effective_until.blank?
      self.effective_until = effective_from + 1.year
    end
  end

  def effective_until_not_before_effective_from
    return if effective_from.blank? || effective_until.blank?

    if effective_until < effective_from
      errors.add(:effective_until, "deve ser posterior ou igual ao início da vigência")
    end
  end

  def safe_date_in_year(date, year)
    if Date.valid_date?(year, date.month, date.day)
      Date.new(year, date.month, date.day)
    else
      Date.new(year, 2, 28)
    end
  end
end
