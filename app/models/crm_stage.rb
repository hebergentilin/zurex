# A column of a CRM funnel: name, color, position and the outcome it stands for
# (still open, won or lost). Positions are 1-based and kept contiguous per funnel.
class CrmStage < ApplicationRecord
  OUTCOME_LABELS = {
    "open" => "Em andamento",
    "won" => "Ganho / concluído",
    "lost" => "Perdido"
  }.freeze

  COLOR_FORMAT = /\A#\h{6}\z/
  # Suggested colors (Zurex navy and orange first), also offered by the color picker.
  PALETTE = %w[#323A6E #F26B35 #64748B #6366F1 #0EA5E9 #14B8A6 #10B981 #84CC16 #F59E0B #F43F5E #A855F7 #EC4899].freeze
  MAX_STAGES = 12

  belongs_to :pipeline, class_name: "CrmPipeline", foreign_key: :crm_pipeline_id, inverse_of: :stages
  has_many :policies, dependent: :restrict_with_error
  has_many :deals, dependent: :restrict_with_error

  enum :outcome, { open: "open", won: "won", lost: "lost" }, prefix: :outcome, validate: true

  normalizes :name, with: ->(n) { n.squish }
  normalizes :color, with: ->(c) { c.strip.upcase }

  validates :name, presence: true, length: { maximum: 40 }
  validates :name, uniqueness: { scope: :crm_pipeline_id, case_sensitive: false }
  validates :color, format: { with: COLOR_FORMAT, message: "deve estar no formato #RRGGBB" }
  validate :stage_limit, on: :create

  before_create :append_to_end
  after_update :sync_deal_closing, if: :saved_change_to_outcome?

  def outcome_label
    OUTCOME_LABELS.fetch(outcome, outcome.to_s.humanize)
  end

  def closed?
    !outcome_open?
  end

  def cards_count
    pipeline.renewals? ? policies.count : deals.count
  end

  def siblings
    pipeline.stages.where.not(id: id)
  end

  # Moves the stage to a 1-based position, shifting the others so positions stay contiguous.
  def move_to!(new_position)
    transaction do
      ordered = pipeline.stages.lock.to_a
      ordered.delete(self)
      index = new_position.to_i.clamp(1, ordered.size + 1) - 1
      ordered.insert(index, self)
      ordered.each_with_index do |stage, i|
        stage.update_columns(position: i + 1, updated_at: Time.current) if stage.position != i + 1
      end
    end
  end

  # Removes the stage, moving its cards (policies or deals, of every user) to `target`.
  # A funnel always keeps at least one stage.
  def destroy_moving_cards_to!(target)
    if pipeline.stages.count <= 1
      errors.add(:base, "O funil precisa de pelo menos uma fase.")
      return false
    end
    if cards_count.positive? && (target.nil? || target == self || target.crm_pipeline_id != crm_pipeline_id)
      errors.add(:base, "Escolha outra fase deste funil para receber os cards.")
      return false
    end

    transaction do
      if target
        policies.update_all(crm_stage_id: target.id, updated_at: Time.current)
        closed_at_sql = target.closed? ? "COALESCE(closed_at, CURRENT_TIMESTAMP)" : "NULL"
        deals.update_all([ "crm_stage_id = ?, closed_at = #{closed_at_sql}, updated_at = ?", target.id, Time.current ])
      end
      destroy!
      pipeline.stages.reload.each_with_index do |stage, i|
        stage.update_columns(position: i + 1) if stage.position != i + 1
      end
    end
    true
  end

  private

  # Turning a stage into won/lost (or back to open) closes or reopens the deals already in it.
  def sync_deal_closing
    closed_at_sql = closed? ? "COALESCE(closed_at, CURRENT_TIMESTAMP)" : "NULL"
    deals.update_all("closed_at = #{closed_at_sql}")
  end

  def append_to_end
    self.position = (pipeline.stages.maximum(:position) || 0) + 1 if position.to_i.zero?
  end

  def stage_limit
    return unless pipeline && pipeline.stages.count >= MAX_STAGES

    errors.add(:base, "Um funil pode ter no máximo #{MAX_STAGES} fases.")
  end
end
