# A CRM funnel. There are two, fixed by key: "renewals" (the policy anniversary Kanban)
# and "sales" (new-business deals). Their stages are shared by the whole team and edited
# under Configurações → Fases do CRM.
class CrmPipeline < ApplicationRecord
  RENEWALS = "renewals".freeze
  SALES = "sales".freeze

  DEFAULTS = {
    RENEWALS => {
      name: "Renovações",
      position: 1,
      stages: [
        [ "Próximos Aniversários", "#64748B", "open" ],
        [ "Em Análise", "#6366F1", "open" ],
        [ "Contato Feito", "#0EA5E9", "open" ],
        [ "Revisão / Proposta", "#F59E0B", "open" ],
        [ "Concluído", "#10B981", "won" ]
      ]
    },
    SALES => {
      name: "Vendas",
      position: 2,
      stages: [
        [ "Lead", "#64748B", "open" ],
        [ "Qualificação", "#6366F1", "open" ],
        [ "Cotação", "#0EA5E9", "open" ],
        [ "Proposta enviada", "#F59E0B", "open" ],
        [ "Ganho", "#10B981", "won" ],
        [ "Perdido", "#F43F5E", "lost" ]
      ]
    }
  }.freeze

  DESCRIPTIONS = {
    RENEWALS => "Colunas do Kanban de Aniversários das apólices.",
    SALES => "Oportunidades de novos negócios, de leads a clientes da carteira."
  }.freeze

  has_many :stages, -> { order(:position, :id) }, class_name: "CrmStage", dependent: :destroy, inverse_of: :pipeline

  validates :key, presence: true, uniqueness: true, inclusion: { in: DEFAULTS.keys }
  validates :name, presence: true

  scope :ordered, -> { order(:position, :id) }

  def self.renewals
    fetch!(RENEWALS)
  end

  def self.sales
    fetch!(SALES)
  end

  def self.fetch!(key)
    find_by(key: key) || begin
      ensure_defaults!
      find_by!(key: key)
    end
  end

  # Creates any missing funnel with its default stages. Existing funnels are left untouched,
  # so the team's edits survive re-running the seed.
  def self.ensure_defaults!
    DEFAULTS.each do |key, config|
      next if exists?(key: key)

      transaction do
        pipeline = create!(key: key, name: config[:name], position: config[:position])
        config[:stages].each_with_index do |(name, color, outcome), index|
          pipeline.stages.create!(name: name, color: color, outcome: outcome, position: index + 1)
        end
      end
    rescue ActiveRecord::RecordNotUnique
      next
    end
  end

  def to_param
    key
  end

  # Cards per stage id, for every user. Policies without a stage sit in the renewals funnel's first stage.
  def card_counts
    counts = if renewals?
      Policy.where(crm_stage_id: stages.select(:id)).group(:crm_stage_id).count
    else
      Deal.where(crm_stage_id: stages.select(:id)).group(:crm_stage_id).count
    end
    if renewals? && (first = stages.first)
      unassigned = Policy.where(crm_stage_id: nil).count
      counts[first.id] = counts.fetch(first.id, 0) + unassigned if unassigned.positive?
    end
    counts
  end

  def card_noun(count)
    if renewals?
      count == 1 ? "apólice" : "apólices"
    else
      count == 1 ? "oportunidade" : "oportunidades"
    end
  end

  def board_path_helper
    renewals? ? :anniversary_kanban_path : :deals_path
  end

  def board_permission
    renewals? ? "kanban.manage" : "deals.manage"
  end

  def renewals?
    key == RENEWALS
  end

  def sales?
    key == SALES
  end

  def description
    DESCRIPTIONS[key]
  end

  # Where new cards enter.
  def first_stage
    stages.first
  end
end
