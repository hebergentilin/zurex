module ApplicationHelper
  def format_cents(cents)
    number_to_currency(BigDecimal(cents.to_i.to_s) / 100, locale: :"pt-BR")
  end

  def format_cents_compact(cents)
    val = BigDecimal(cents.to_i.to_s) / 100
    if val >= 1_000_000
      "R$ #{number_with_precision(val / 1_000_000, precision: 2, strip_insignificant_zeros: false, locale: :'pt-BR')} mi"
    elsif val >= 100_000
      "R$ #{number_with_precision(val / 1_000, precision: 0, locale: :'pt-BR')} mil"
    else
      format_cents(cents)
    end
  end

  def format_pct(number)
    number_to_percentage(number.to_f, precision: (number.to_f % 1).zero? ? 0 : 1, locale: :"pt-BR")
  end

  def user_initials(name)
    parts = name.to_s.strip.split(/\s+/)
    return "ZR" if parts.empty?
    return parts.first[0, 2].upcase if parts.size == 1

    "#{parts.first[0]}#{parts.last[0]}".upcase
  end

  def current_section_title
    if nav_tab_active?(:dashboard)
      "Painel Executivo"
    elsif nav_tab_active?(:agenda)
      "Agenda"
    elsif nav_tab_active?(:clients)
      "Clientes & Portal"
    elsif nav_tab_active?(:policies)
      "Apólices de Vida"
    elsif nav_tab_active?(:kanban)
      "Kanban de Aniversários"
    elsif nav_tab_active?(:deals)
      "Funil de Vendas"
    elsif nav_tab_active?(:crm_stages)
      "Fases do CRM"
    elsif nav_tab_active?(:radar)
      "Radar de Ações"
    elsif nav_tab_active?(:protection)
      "Lacuna de Proteção"
    elsif nav_tab_active?(:settings)
      "Configurações"
    elsif nav_tab_active?(:users)
      "Usuários"
    elsif nav_tab_active?(:profile)
      "Meu perfil"
    else
      "Zurex Vida"
    end
  end

  def nav_tab_active?(section)
    case section
    when :dashboard then controller_name == "dashboard"
    when :agenda then controller_name == "tasks"
    when :clients then controller_name.in?(%w[clients client_portal_accesses client_registration_links])
    when :policies then controller_name.in?(%w[policies installments policy_notes])
    when :kanban then controller_name == "anniversary_kanban"
    when :deals then controller_name == "deals"
    when :crm_stages then controller_path.in?(%w[crm/pipelines crm/stages])
    when :radar then controller_name == "radar"
    when :protection then controller_name == "protection_gaps"
    when :settings then controller_name == "settings"
    when :users then controller_path == "admin/users"
    when :profile then controller_name == "profiles"
    else false
    end
  end

  SIDEBAR_ITEM_BASE_CLASSES = "flex items-center justify-between gap-2.5 rounded-xl px-3 py-2.5 text-sm transition " \
    "lg:sidebar-collapsed:justify-center lg:sidebar-collapsed:px-0".freeze

  def sidebar_item_classes(active)
    state = if active
      "bg-[#323A6E] text-white font-bold shadow-xs"
    else
      "text-[#585858] dark:text-slate-300 font-medium hover:bg-[#F3F5FB] dark:hover:bg-white/5 hover:text-[#323A6E] dark:hover:text-white"
    end

    "#{SIDEBAR_ITEM_BASE_CLASSES} #{state}"
  end

  # Link for the staff sidebar. The block renders the icon; the label and the optional
  # badge collapse away in icon-rail mode, where the badge becomes a dot on the icon.
  def sidebar_link(label, path, tab:, badge: nil, badge_classes: nil, dot_classes: nil, badge_title: nil, &icon)
    active = nav_tab_active?(tab)
    show_badge = badge.to_i.positive?

    link_to path, title: label, class: sidebar_item_classes(active), aria: { current: ("page" if active) } do
      icon_wrapper = tag.span(class: "relative shrink-0") do
        safe_join([
          capture(&icon),
          (tag.span(class: "hidden lg:sidebar-collapsed:block absolute -top-1 -right-1 h-2 w-2 rounded-full #{dot_classes}") if show_badge)
        ])
      end

      safe_join([
        tag.span(class: "flex items-center gap-3 min-w-0") do
          safe_join([ icon_wrapper, tag.span(label, class: "truncate lg:sidebar-collapsed:hidden") ])
        end,
        (tag.span(badge, title: badge_title, class: "inline-flex items-center justify-center rounded-full px-2 py-0.5 text-[11px] font-bold leading-none tabular-nums lg:sidebar-collapsed:hidden #{badge_classes}") if show_badge)
      ])
    end
  end

  CRM_BOARD_XL_COLUMNS = {
    1 => "xl:grid-cols-1", 2 => "xl:grid-cols-2", 3 => "xl:grid-cols-3", 4 => "xl:grid-cols-4", 5 => "xl:grid-cols-5"
  }.freeze

  # Up to five stages fill the width; more stages scroll sideways with fixed-width columns.
  def crm_board_grid_classes(stage_count)
    if stage_count <= 5
      "grid grid-cols-1 md:grid-cols-3 #{CRM_BOARD_XL_COLUMNS.fetch([ stage_count, 1 ].max)} gap-4 items-start"
    else
      "grid grid-flow-col auto-cols-[minmax(16rem,1fr)] gap-4 items-start overflow-x-auto pb-3"
    end
  end

  def crm_outcome_badge_classes(outcome)
    case outcome.to_s
    when "won" then "bg-emerald-100 text-emerald-800 dark:bg-emerald-500/20 dark:text-emerald-300"
    when "lost" then "bg-rose-100 text-rose-800 dark:bg-rose-500/20 dark:text-rose-300"
    else "bg-slate-100 text-slate-700 dark:bg-white/10 dark:text-slate-300"
    end
  end

  def status_badge_classes(status)
    case status.to_s
    when "active", "paid", "completed"
      "bg-emerald-50 text-emerald-700 ring-1 ring-inset ring-emerald-600/20 dark:bg-emerald-500/15 dark:text-emerald-300 dark:ring-emerald-400/30"
    when "overdue"
      "bg-rose-50 text-rose-700 ring-1 ring-inset ring-rose-600/20 dark:bg-rose-500/15 dark:text-rose-300 dark:ring-rose-400/30"
    when "proposal", "pending"
      "bg-amber-50 text-amber-800 ring-1 ring-inset ring-amber-600/25 dark:bg-amber-500/15 dark:text-amber-300 dark:ring-amber-400/30"
    when "expired"
      "bg-orange-50 text-orange-800 ring-1 ring-inset ring-orange-600/25 dark:bg-orange-500/15 dark:text-orange-300 dark:ring-orange-400/30"
    else
      "bg-slate-100 text-slate-600 ring-1 ring-inset ring-slate-500/20 dark:bg-slate-800 dark:text-slate-400 dark:ring-slate-600/30"
    end
  end

  def health_score_classes(score)
    case score.to_i
    when 85..100
      "bg-emerald-50 text-emerald-700 ring-emerald-600/25 dark:bg-emerald-500/15 dark:text-emerald-300 dark:ring-emerald-400/30"
    when 65..84
      "bg-sky-50 text-sky-700 ring-sky-600/25 dark:bg-sky-500/15 dark:text-sky-300 dark:ring-sky-400/30"
    when 40..64
      "bg-amber-50 text-amber-800 ring-amber-600/25 dark:bg-amber-500/15 dark:text-amber-300 dark:ring-amber-400/30"
    else
      "bg-rose-50 text-rose-700 ring-rose-600/25 dark:bg-rose-500/15 dark:text-rose-300 dark:ring-rose-400/30"
    end
  end

  def radar_severity_classes(severity)
    case severity.to_sym
    when :critical
      "border-l-4 border-l-rose-500 bg-white dark:bg-[#161E38]"
    when :high
      "border-l-4 border-l-[#F26B35] bg-white dark:bg-[#161E38]"
    when :medium
      "border-l-4 border-l-amber-400 bg-white dark:bg-[#161E38]"
    else
      "border-l-4 border-l-[#323A6E] dark:border-l-indigo-400 bg-white dark:bg-[#161E38]"
    end
  end
end
