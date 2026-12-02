import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["textarea", "whatsappLink", "copyLabel"]
  static values = { phone: String }

  connect() {
    this.syncLink()
  }

  syncLink() {
    if (!this.hasTextareaTarget || !this.hasWhatsappLinkTarget) return
    const encoded = encodeURIComponent(this.textareaTarget.value)
    const phone = this.phoneValue || ""
    this.whatsappLinkTarget.href = phone ? `https://wa.me/${phone}?text=${encoded}` : `https://wa.me/?text=${encoded}`
  }

  async copy(event) {
    event.preventDefault()
    if (!this.hasTextareaTarget) return

    try {
      await navigator.clipboard.writeText(this.textareaTarget.value)
      if (this.hasCopyLabelTarget) {
        const original = this.copyLabelTarget.textContent
        this.copyLabelTarget.textContent = "Copiado!"
        setTimeout(() => { this.copyLabelTarget.textContent = original }, 2000)
      }
    } catch (_) {
      this.textareaTarget.select()
    }
  }

  close(event) {
    if (event) event.preventDefault()
    const frame = document.getElementById("modal_frame")
    if (frame) frame.innerHTML = ""
  }
}
