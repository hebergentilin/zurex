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

  def nav_tab_active?(section)
    case section
    when :dashboard then controller_name == "dashboard"
    when :policies then controller_name.in?(%w[policies installments policy_notes])
    when :radar then controller_name == "radar"
    when :protection then controller_name == "protection_gaps"
    when :settings then controller_name == "settings"
    else false
    end
  end

  def status_badge_classes(status)
    case status.to_s
    when "active", "paid"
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
