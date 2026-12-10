import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

export default class extends Controller {
  static values = { window: String }

  dragStart(event) {
    const card = event.currentTarget
    event.dataTransfer.effectAllowed = "move"
    event.dataTransfer.setData("text/plain", card.dataset.moveUrl)
    card.classList.add("opacity-50")
  }

  dragEnd(event) {
    event.currentTarget.classList.remove("opacity-50")
    this.clearHighlights()
  }

  dragOver(event) {
    event.preventDefault()
    event.dataTransfer.dropEffect = "move"
    event.currentTarget.classList.add("ring-2", "ring-[#F26B35]")
  }

  dragLeave(event) {
    event.currentTarget.classList.remove("ring-2", "ring-[#F26B35]")
  }

  async drop(event) {
    event.preventDefault()
    const column = event.currentTarget
    column.classList.remove("ring-2", "ring-[#F26B35]")

    const moveUrl = event.dataTransfer.getData("text/plain")
    const targetStage = column.dataset.stage
    if (!moveUrl || !targetStage) return

    const csrfToken = document.querySelector("meta[name='csrf-token']")?.content
    const body = new URLSearchParams({ stage: targetStage })
    if (this.windowValue) body.append("window", this.windowValue)

    const response = await fetch(moveUrl, {
      method: "PATCH",
      headers: {
        "X-CSRF-Token": csrfToken,
        "Accept": "text/vnd.turbo-stream.html",
        "Content-Type": "application/x-www-form-urlencoded;charset=UTF-8"
      },
      body: body.toString()
    })

    if (response.ok) {
      const streamHtml = await response.text()
      Turbo.renderStreamMessage(streamHtml)
    }
  }

  clearHighlights() {
    this.element.querySelectorAll("[data-stage]").forEach((col) => {
      col.classList.remove("ring-2", "ring-[#F26B35]")
    })
  }
}
