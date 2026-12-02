import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["badge", "warning", "totalText"]

  connect() {
    this.recalculate()
  }

  recalculate() {
    const items = this.element.querySelectorAll("[data-nested-item]:not(.hidden)")
    let total = 0
    let count = 0

    items.forEach((item) => {
      const input = item.querySelector("[data-beneficiary-percentage]")
      if (!input) return
      const raw = (input.value || "").replace(",", ".")
      const num = parseFloat(raw)
      if (!isNaN(num) && num > 0) {
        total += num
        count += 1
      }
    })

    const rounded = Math.round(total * 100) / 100
    const formatted = rounded.toLocaleString("pt-BR", { minimumFractionDigits: rounded % 1 === 0 ? 0 : 2, maximumFractionDigits: 2 }) + "%"
    const isConsistent = count > 0 && Math.abs(rounded - 100) < 0.01

    if (this.hasTotalTextTarget) {
      this.totalTextTarget.textContent = formatted
    }

    if (this.hasBadgeTarget) {
      this.badgeTarget.classList.toggle("bg-emerald-50", isConsistent)
      this.badgeTarget.classList.toggle("text-emerald-700", isConsistent)
      this.badgeTarget.classList.toggle("bg-amber-50", !isConsistent)
      this.badgeTarget.classList.toggle("text-amber-800", !isConsistent)
    }

    if (this.hasWarningTarget) {
      this.warningTarget.classList.toggle("hidden", isConsistent)
    }
  }
}
