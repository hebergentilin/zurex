# Agenda: the signed-in user's tasks, as a month calendar or a list. New and edit open in the
# layout's modal frame; a saved form goes back to the page it was opened from (return_to).
class TasksController < ApplicationController
  VIEWS = %w[calendar list].freeze
  FILTERS = {
    "open" => "Abertas",
    "overdue" => "Atrasadas",
    "today" => "Hoje",
    "completed" => "Concluídas",
    "all" => "Todas"
  }.freeze

  before_action -> { require_permission!("activities.manage") }
  before_action :set_task, only: %i[edit update destroy toggle]

  def index
    @view = agenda_view
    @today = Date.current
    @google_connection = current_user.google_calendar_connection

    if @view == "calendar"
      load_calendar
    else
      load_list
    end
  end

  def new
    @task = current_user.tasks.build(
      due_on: parse_date(params[:date]) || Date.current,
      kind: params[:kind].presence_in(Task::KIND_LABELS.keys) || "call",
      client_id: owned_id(current_user.clients, params[:client_id]),
      deal_id: owned_id(current_user.deals, params[:deal_id]),
      policy_id: owned_id(current_user.policies, params[:policy_id])
    )
    @task.client ||= @task.policy&.client unless @task.deal_id
    load_form_options
  end

  def create
    @task = current_user.tasks.build(task_params)

    if @task.save
      redirect_to return_path, notice: "Tarefa \"#{@task.title}\" criada para #{I18n.l(@task.calendar_on, format: '%d/%m')}.", status: :see_other
    else
      render_form_errors(:new)
    end
  end

  def edit
    load_form_options
  end

  def update
    if @task.update(task_params)
      redirect_to return_path, notice: "Tarefa \"#{@task.title}\" atualizada.", status: :see_other
    else
      render_form_errors(:edit)
    end
  end

  def destroy
    @task.destroy!
    redirect_to return_path, notice: "Tarefa \"#{@task.title}\" excluída.", status: :see_other
  end

  def toggle
    @task.toggle_completion!
    redirect_to return_path, status: :see_other
  end

  private

  def set_task
    @task = current_user.tasks.find(params[:id])
  end

  def task_params
    params.require(:task).permit(
      :title, :notes, :kind, :status, :priority, :related, :policy_id,
      :all_day, :start_on, :start_time, :due_on, :due_time,
      :estimate_hours, :estimate_mins, :reminder_minutes, :recurrence
    )
  end

  def agenda_view
    if params[:view].in?(VIEWS)
      cookies[:agenda_view] = { value: params[:view], expires: 1.year, same_site: :lax, httponly: true }
    end

    cookies[:agenda_view].presence_in(VIEWS) || VIEWS.first
  end

  def load_calendar
    @month = parse_month(params[:month]) || @today.beginning_of_month
    @selected_day = parse_date(params[:day])
    @selected_day = nil unless @selected_day && @selected_day.beginning_of_month == @month
    @selected_day ||= @today.beginning_of_month == @month ? @today : @month

    grid = @month.beginning_of_week(:sunday)..@month.end_of_month.end_of_week(:sunday)
    @days = grid.to_a
    @tasks_by_day = current_user.tasks.calendar_between(grid).includes(:client, :policy, deal: %i[crm_stage client])
      .calendar_order.group_by(&:calendar_on)
    @show_google = google_events_visible?
    @events_by_day = Hash.new { |hash, day| hash[day] = [] }
    if @show_google && @google_connection
      current_user.calendar_events.overlapping(grid).chronological.each do |event|
        event.days_within(grid).each { |day| @events_by_day[day] << event }
      end
    end

    @overdue = current_user.tasks.overdue.includes(:client, :policy, deal: %i[crm_stage client]).chronological.limit(5).to_a
    @overdue_count = current_user.tasks.overdue.count
  end

  # Google events on the calendar: on by default; ?google=0/1 switches and a cookie remembers.
  def google_events_visible?
    if params[:google].in?(%w[0 1])
      cookies[:agenda_google] = { value: params[:google], expires: 1.year, same_site: :lax, httponly: true }
    end

    cookies[:agenda_google] != "0"
  end

  def load_list
    @filter = params[:filter].presence_in(FILTERS.keys) || "open"
    @query = params[:q].to_s.strip
    @kind = params[:kind].presence_in(Task::KIND_LABELS.keys)

    base = current_user.tasks
    base = base.where(kind: @kind) if @kind
    base = search(base, @query) if @query.present?

    @counts = FILTERS.keys.index_with { |filter| filtered(base, filter).count }
    @tasks = filtered(base, @filter).includes(:client, :policy, deal: %i[crm_stage client]).chronological.limit(200)
  end

  def filtered(scope, filter)
    case filter
    when "open" then scope.open
    when "overdue" then scope.overdue
    when "today" then scope.due_today
    when "completed" then scope.completed
    else scope
    end
  end

  def search(scope, query)
    term = "%#{ActiveRecord::Base.sanitize_sql_like(query)}%"
    scope.left_joins(:client, :deal, :policy).where(
      "tasks.title ILIKE :term OR clients.name ILIKE :term OR deals.title ILIKE :term OR deals.contact_name ILIKE :term " \
      "OR policies.policy_number ILIKE :term OR policies.product_name ILIKE :term",
      term: term
    )
  end

  def load_form_options
    @clients = current_user.clients.order(:name).select(:id, :name)
    @deals = current_user.deals.where(closed_at: nil).or(current_user.deals.where(id: @task.deal_id))
      .includes(:crm_stage, :client).order(:title)
    @policies = current_user.policies.includes(:client).order(:product_name)
    @return_to = return_path
  end

  def render_form_errors(action)
    load_form_options
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace("modal_frame", template: "tasks/#{action}"), status: :unprocessable_entity
      end
      format.html { render action, status: :unprocessable_entity }
    end
  end

  # Only paths of this app; anything else falls back to the Agenda.
  def return_path
    target = params[:return_to].to_s
    target.start_with?("/") && !target.start_with?("//") ? target : tasks_path
  end

  def owned_id(scope, id)
    scope.where(id: id).pick(:id) if id.present?
  end

  def parse_date(value)
    Date.iso8601(value.to_s) if value.present?
  rescue Date::Error
    nil
  end

  def parse_month(value)
    Date.strptime(value.to_s, "%Y-%m") if value.present?
  rescue Date::Error
    nil
  end
end
