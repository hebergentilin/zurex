module TasksHelper
  # Small colored chip of a task in a calendar cell.
  def task_chip_classes(task)
    state = if task.completed? || task.canceled?
      "bg-emerald-50 text-emerald-800 line-through dark:bg-emerald-500/15 dark:text-emerald-300"
    elsif task.overdue?
      "bg-rose-100 text-rose-800 font-bold dark:bg-rose-500/20 dark:text-rose-300"
    else
      "bg-[#323A6E]/10 text-[#323A6E] dark:bg-indigo-400/20 dark:text-indigo-200"
    end
    "block truncate rounded-md px-1.5 py-0.5 text-[11px] leading-4 #{state}"
  end

  # [label, classes] of the task's situation; overdue wins over "A fazer".
  def task_status_badge(task)
    label, classes = if task.overdue?
      [ "Atrasada", "bg-rose-100 text-rose-800 dark:bg-rose-500/20 dark:text-rose-300" ]
    else
      case task.status
      when "completed" then [ task.status_label, "bg-emerald-100 text-emerald-800 dark:bg-emerald-500/20 dark:text-emerald-300" ]
      when "canceled" then [ task.status_label, "bg-slate-100 text-slate-600 dark:bg-white/10 dark:text-slate-300" ]
      when "in_progress" then [ task.status_label, "bg-sky-100 text-sky-800 dark:bg-sky-500/20 dark:text-sky-300" ]
      else [ task.status_label, "bg-[#323A6E]/10 text-[#323A6E] dark:bg-indigo-400/20 dark:text-indigo-200" ]
      end
    end
    tag.span(label, class: "inline-flex whitespace-nowrap rounded-full px-2.5 py-0.5 text-[11px] font-bold #{classes}")
  end

  def task_due_classes(task)
    if task.overdue? then "text-rose-700 dark:text-rose-300"
    elsif task.due_today? then "text-[#C2410C] dark:text-orange-300"
    else "text-slate-900 dark:text-white"
    end
  end

  # "Hoje 18:00", "Amanhã", "15/12 10:00".
  def task_due_text(task, today = Date.current)
    day = case task.due_on
    when today then "Hoje"
    when today + 1 then "Amanhã"
    else I18n.l(task.due_on, format: "%d/%m")
    end
    [ day, task.due_time&.strftime("%H:%M") ].compact.join(" ")
  end

  # Options of the "Cliente ou lead" select, grouped: clients, then open opportunities of the funnel.
  def task_related_options(task, clients, deals)
    groups = {
      "Clientes da carteira" => clients.map { |client| [ client.name, "client:#{client.id}" ] },
      "Leads e oportunidades do Funil de Vendas" => deals.map do |deal|
        [ "#{deal.display_name} — #{deal.title} (#{deal.crm_stage.name})", "deal:#{deal.id}" ]
      end
    }.reject { |_, options| options.empty? }

    grouped_options_for_select(groups, task.related)
  end

  # Tasks and Google events of one day, in time order (all-day ones first): [[:task, task], [:event, event]].
  def agenda_day_entries(tasks, events, day)
    entries = tasks.map { |task| [ :task, task, (task.start_on ? task.start_time : task.due_time)&.strftime("%H:%M") ] } +
      events.map { |event| [ :event, event, (event.starts_at.strftime("%H:%M") if !event.all_day? && event.start_on == day) ] }
    entries.sort_by { |_, _, time| time || "" }.map { |type, record, _| [ type, record ] }
  end

  def google_chip_classes
    "block truncate rounded-md border border-dashed border-slate-400 dark:border-slate-500 bg-white dark:bg-transparent px-1.5 py-0.5 text-[11px] leading-4 text-[#585858] dark:text-slate-300"
  end

  def task_calendar_month_label(month)
    "#{I18n.t('date.month_names')[month.month]} de #{month.year}"
  end

  def task_day_title(day, today = Date.current)
    title = "#{I18n.t('date.day_names')[day.wday]}, #{day.day} de #{I18n.t('date.month_names')[day.month].downcase}"
    day == today ? "#{title} · hoje" : title
  end
end
