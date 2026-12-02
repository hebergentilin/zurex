import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { text: String }
  static targets = ["label"]

  async copy(event) {
    event.preventDefault()
    if (!this.textValue) return

    try {
      await navigator.clipboard.writeText(this.textValue)
      if (this.hasLabelTarget) {
        const previous = this.labelTarget.textContent
        this.labelTarget.textContent = "Copiado!"
        setTimeout(() => { this.labelTarget.textContent = previous }, 2000)
      }
    } catch (_) {
      window.prompt("Copie o link abaixo:", this.textValue)
    }
  }
}
