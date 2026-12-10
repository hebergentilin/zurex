import { Controller } from "@hotwired/stimulus"

// A dialog rendered into the layout's "modal_frame" turbo frame. Closing empties the frame;
// Esc and a click on the backdrop close it too.
export default class extends Controller {
  connect() {
    this.previousFocus = document.activeElement
    const field = this.element.querySelector("[autofocus], input:not([type=hidden]), select, button")
    field?.focus()
  }

  close(event) {
    event?.preventDefault()
    const frame = this.element.closest("turbo-frame")
    if (frame) frame.innerHTML = ""
    this.previousFocus?.focus?.()
  }

  backdrop(event) {
    if (event.target === this.element) this.close(event)
  }
}
