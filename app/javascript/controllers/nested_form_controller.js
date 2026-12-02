import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["container", "template"]

  add(event) {
    event.preventDefault()
    const content = this.templateTarget.innerHTML.replace(/NEW_RECORD/g, new Date().getTime().toString() + Math.floor(Math.random() * 1000))
    this.containerTarget.insertAdjacentHTML("beforeend", content)
    this.element.dispatchEvent(new CustomEvent("nested-form:changed", { bubbles: true }))
  }

  remove(event) {
    event.preventDefault()
    const wrapper = event.target.closest("[data-nested-item]")
    if (!wrapper) return

    const destroyInput = wrapper.querySelector("input[name*='[_destroy]']")
    if (destroyInput && wrapper.dataset.newRecord !== "true") {
      destroyInput.value = "1"
      wrapper.classList.add("hidden")
    } else {
      wrapper.remove()
    }
    this.element.dispatchEvent(new CustomEvent("nested-form:changed", { bubbles: true }))
  }
}
