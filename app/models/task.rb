# A task in the Agenda. It may point to a client of the portfolio (and one of their policies) or to
# a lead/opportunity of the sales funnel (a Deal), or to nothing: an internal task.
#
# Dates: the task shows in the calendar on its start day, or on its due day when it has no start.
# Times are optional: without them the task takes the whole day ("Dia inteiro").
class Task < ApplicationRecord
  KIND_LABELS = {
    "call" => "Ligação",
    "whatsapp" => "WhatsApp",
    "meeting" => "Reunião",
    "email" => "E-mail",
    "visit" => "Visita",
    "documents" => "Documentos",
    "renewal" => "Renovação",
    "review" => "Revisão de Carteira",
    "post_sale" => "Pós-venda",
    "other" => "Outro"
  }.freeze

  STATUS_LABELS = {
    "pending" => "A fazer",
    "in_progress" => "Em andamento",
    "completed" => "Concluída",
    "canceled" => "Cancelada"
  }.freeze
  OPEN_STATUSES = %w[pending in_progress].freeze

  PRIORITY_LABELS = { "low" => "Baixa", "medium" => "Média", "high" => "Alta" }.freeze

  REMINDER_LABELS = {
    0 => "Na hora",
    15 => "15 min antes",
    30 => "30 min antes",
    60 => "1 h antes",
    1440 => "1 dia antes"
  }.freeze

  RECURRENCE_LABELS = {
    "none" => "Não se repete",
    "weekly" => "Toda semana",
    "monthly" => "Todo mês",
    "yearly" => "Todo ano"
  }.freeze
  RECURRENCE_STEPS = { "weekly" => 1.week, "monthly" => 1.month, "yearly" => 1.year }.freeze

  # Reminders of all-day tasks go out at this hour.
  ALL_DAY_REMINDER_HOUR = 8

  # Times are wall-clock times of the task's own day, not instants: no time zone conversion.
  self.skip_time_zone_conversion_for_attributes = %i[start_time due_time]

  belongs_to :user
  belongs_to :client, optional: true, inverse_of: :tasks
  belongs_to :deal, optional: true
  belongs_to :policy, optional: true

  enum :kind, KIND_LABELS.keys.index_with(&:itself), validate: true
  enum :status, STATUS_LABELS.keys.index_with(&:itself), validate: true
  enum :priority, PRIORITY_LABELS.keys.index_with(&:itself), prefix: true, validate: true
  enum :recurrence, RECURRENCE_LABELS.keys.index_with(&:itself), prefix: true, validate: true

  normalizes :title, with: ->(title) { title.strip }
  normalizes :notes, with: ->(notes) { notes.strip.presence }

  validates :title, presence: true, length: { maximum: 120 }
  validates :due_on, presence: true
  validates :estimate_minutes, numericality: { only_integer: true, in: 0..(24 * 60 * 30) }, allow_nil: true
  validates :reminder_minutes, inclusion: { in: REMINDER_LABELS.keys }, allow_nil: true
  validate :start_not_after_due
  validate :single_relation
  validate :related_records_belong_to_owner
  validate :policy_matches_client

  before_validation :apply_all_day
  before_validation :take_client_from_policy
  before_save :track_completion
  before_save :schedule_reminder
  after_save :create_next_occurrence, if: :spawn_next_occurrence?

  scope :open, -> { where(status: OPEN_STATUSES) }
  scope :calendar_between, ->(range) { where("COALESCE(tasks.start_on, tasks.due_on) BETWEEN ? AND ?", range.begin, range.end) }
  scope :overdue, ->(now = Time.current) {
    open.where(
      "tasks.due_on < :today OR (tasks.due_on = :today AND tasks.due_time IS NOT NULL AND tasks.due_time < :time)",
      today: now.to_date, time: now.strftime("%H:%M:%S")
    )
  }
  scope :due_today, ->(now = Time.current) { open.where(due_on: now.to_date) }
  scope :chronological, -> { order(:due_on, Arel.sql("tasks.due_time ASC NULLS FIRST"), :id) }
  scope :calendar_order, -> {
    order(Arel.sql("COALESCE(tasks.start_on, tasks.due_on)"), Arel.sql("COALESCE(tasks.start_time, tasks.due_time) ASC NULLS FIRST"), :id)
  }
  scope :reminders_due, ->(now = Time.current) { open.where(reminded_at: nil).where(remind_at: ..now) }

  # --- "Dia inteiro": no times. Unset, it is derived from the times. ---

  def all_day
    @all_day.nil? ? (start_time.nil? && due_time.nil?) : @all_day
  end
  alias_method :all_day?, :all_day

  def all_day=(value)
    @all_day = ActiveModel::Type::Boolean.new.cast(value)
  end

  # --- Estimate, typed as hours + minutes in the form. ---

  def estimate_hours
    estimate_minutes&./(60)
  end

  def estimate_mins
    estimate_minutes&.%(60)
  end

  def estimate_hours=(value)
    @estimate_hours = value
    assign_estimate
  end

  def estimate_mins=(value)
    @estimate_mins = value
    assign_estimate
  end

  # --- The CRM link, one select in the form: "client:ID", "deal:ID" or blank. ---

  def related
    if deal_id then "deal:#{deal_id}"
    elsif client_id then "client:#{client_id}"
    end
  end

  def related=(value)
    type, id = value.to_s.split(":", 2)
    self.client_id = (id if type == "client")
    self.deal_id = (id if type == "deal")
  end

  # --- State ---

  def open?
    status.in?(OPEN_STATUSES)
  end

  def calendar_on
    start_on || due_on
  end

  def due_at
    combine(due_on, due_time)
  end

  def starts_at
    start_on ? combine(start_on, start_time) : (combine(due_on, due_time) if due_time)
  end

  def overdue?(now = Time.current)
    return false unless open? && due_on

    due_on < now.to_date || (due_on == now.to_date && due_time.present? && due_at < now)
  end

  def due_today?(now = Time.current)
    open? && due_on == now.to_date
  end

  def toggle_completion!
    update!(status: completed? || canceled? ? "pending" : "completed")
  end

  # --- Labels ---

  def kind_label = KIND_LABELS.fetch(kind, kind.to_s.humanize)
  def status_label = STATUS_LABELS.fetch(status, status.to_s.humanize)
  def priority_label = PRIORITY_LABELS.fetch(priority, priority.to_s.humanize)
  def recurrence_label = RECURRENCE_LABELS.fetch(recurrence, recurrence.to_s)
  def reminder_label = reminder_minutes.nil? ? "Sem lembrete" : REMINDER_LABELS[reminder_minutes]

  # "10:00", or "Dia todo".
  def time_label
    time = start_on ? start_time : due_time
    time ? time.strftime("%H:%M") : "Dia todo"
  end

  # "10/12", "10/12 18:00".
  def due_label
    [ I18n.l(due_on, format: "%d/%m"), due_time&.strftime("%H:%M") ].compact.join(" ")
  end

  # "45 min", "1 h", "1 h 30".
  def estimate_label
    return if estimate_minutes.nil?

    hours, minutes = estimate_minutes.divmod(60)
    return "#{minutes} min" if hours.zero?

    minutes.zero? ? "#{hours} h" : "#{hours} h #{minutes.to_s.rjust(2, '0')}"
  end

  # [[label, text], ...] for the CRM link, e.g. [["Cliente", "Mariana"], ["Apólice", "Vida nº 0183"]].
  def relation_lines
    lines = []
    if deal
      lines << [ deal.client ? "Oportunidade" : "Lead", "#{deal.display_name} · #{deal.crm_stage.name}" ]
    elsif client
      lines << [ "Cliente", client.name ]
    end
    lines << [ "Apólice", self.class.policy_label(policy) ] if policy
    lines
  end

  def self.policy_label(policy)
    [ policy.product_name, ("nº #{policy.policy_number}" if policy.policy_number.present?) ].compact.join(" ")
  end

  private

  def combine(date, time)
    return if date.nil?

    time ? Time.zone.local(date.year, date.month, date.day, time.hour, time.min) : date.in_time_zone
  end

  def assign_estimate
    hours = @estimate_hours.to_s.strip
    minutes = @estimate_mins.to_s.strip
    self.estimate_minutes = hours.empty? && minutes.empty? ? nil : (hours.to_i * 60) + minutes.to_i
  end

  def apply_all_day
    self.start_time = self.due_time = nil if @all_day
    self.start_time = nil if start_on.nil?
  end

  def take_client_from_policy
    self.client = policy.client if policy && client.nil? && deal.nil?
  end

  def track_completion
    return unless will_save_change_to_status?

    self.completed_at = completed? ? (completed_at || Time.current) : nil
  end

  def schedule_reminder
    anchor = starts_at || due_at
    anchor = anchor.change(hour: ALL_DAY_REMINDER_HOUR) if anchor && all_day?
    new_remind_at = reminder_minutes && anchor ? anchor - reminder_minutes.minutes : nil

    self.reminded_at = nil if new_remind_at != remind_at
    self.remind_at = new_remind_at
  end

  def spawn_next_occurrence?
    !recurrence_none? && saved_change_to_status? && completed?
  end

  # A repeating task, once completed, brings the next one, with every date moved by one step.
  def create_next_occurrence
    step = RECURRENCE_STEPS.fetch(recurrence)
    next_due = due_on + step
    return if user.tasks.where(title: title, due_on: next_due, client_id: client_id, deal_id: deal_id, policy_id: policy_id).exists?

    user.tasks.create!(
      attributes.slice(*%w[title notes kind priority client_id deal_id policy_id start_time due_time estimate_minutes reminder_minutes recurrence])
        .merge(status: "pending", start_on: start_on && start_on + step, due_on: next_due)
    )
  end

  def start_not_after_due
    return if start_on.nil? || due_on.nil?

    if start_on > due_on || (start_on == due_on && start_time && due_time && start_time > due_time)
      errors.add(:start_on, "não pode ser depois do prazo")
    end
  end

  def single_relation
    errors.add(:base, "Ligue a tarefa a um cliente ou a um lead, não aos dois.") if client_id && deal_id
  end

  def related_records_belong_to_owner
    errors.add(:client, "não encontrado") if client && client.user_id != user_id
    errors.add(:deal, "não encontrado") if deal && deal.user_id != user_id
    errors.add(:policy, "não encontrada") if policy && policy.user_id != user_id
  end

  def policy_matches_client
    return if policy.nil?

    if deal
      errors.add(:policy, "não se aplica a um lead")
    elsif client && policy.client_id != client_id
      errors.add(:policy, "não é deste cliente")
    end
  end
end
