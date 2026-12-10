import { Controller } from "@hotwired/stimulus"

// Task form: the policy select follows the "Cliente ou lead" choice. A client shows only their
// policies; a lead (an opportunity of the funnel) has none, so the field gives way to a note.
export default class extends Controller {
  static targets = ["related", "policy", "policyField", "leadNote"]

  connect() {
    this.sync()
  }

  sync() {
    const [type, id] = this.relatedTarget.value.split(":")
    const isLead = type === "deal"
    const clientId = type === "client" ? id : null

    for (const option of this.policyTarget.options) {
      if (!option.value) continue
      const visible = !isLead && (clientId === null || option.dataset.clientId === clientId)
      option.hidden = !visible
      option.disabled = !visible
    }
    if (this.policyTarget.selectedOptions[0]?.disabled) this.policyTarget.value = ""

    this.policyFieldTarget.hidden = isLead
    this.leadNoteTarget.hidden = !isLead
  }
}
