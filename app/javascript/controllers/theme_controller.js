import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { preference: String }
  static targets = ["label"]

  connect() {
    this.boundMediaChange = () => this.applyTheme()
    this.mediaQuery.addEventListener("change", this.boundMediaChange)
    this.applyTheme()
  }

  // Stimulus calls target callbacks before connect(), so nothing used here may depend on state set in connect().
  labelTargetConnected() {
    this.applyTheme()
  }

  disconnect() {
    if (this.boundMediaChange) {
      this.mediaQuery.removeEventListener("change", this.boundMediaChange)
    }
  }

  get mediaQuery() {
    this._mediaQuery ||= window.matchMedia("(prefers-color-scheme: dark)")
    return this._mediaQuery
  }

  toggle() {
    const current = this.currentMode()
    const next = current === "dark" ? "light" : "dark"
    localStorage.setItem("zurex_theme", next)
    this.applyTheme()
  }

  setMode(event) {
    const mode = event.params.mode || event.target.value
    if (mode === "system") {
      localStorage.removeItem("zurex_theme")
    } else {
      localStorage.setItem("zurex_theme", mode)
    }
    this.applyTheme()
  }

  currentMode() {
    const saved = localStorage.getItem("zurex_theme")
    if (saved === "dark" || saved === "light") return saved
    if (this.preferenceValue === "dark" || this.preferenceValue === "light") return this.preferenceValue
    return this.mediaQuery.matches ? "dark" : "light"
  }

  applyTheme() {
    const isDark = this.currentMode() === "dark"
    document.documentElement.classList.toggle("dark", isDark)
    if (this.hasLabelTarget) {
      this.labelTarget.textContent = isDark ? "Claro" : "Escuro"
    }
  }
}
