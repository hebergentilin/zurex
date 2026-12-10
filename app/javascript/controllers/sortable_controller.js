import Sortable from "@stimulus-components/sortable"

// Stimulus Components sortable: dragging a row by its handle PATCHes its new 1-based position
// to the row's data-sortable-update-url (see Crm::StagesController#reorder).
export default class extends Sortable {
  get defaultOptions() {
    return { ghostClass: "opacity-40", chosenClass: "ring-2" }
  }
}
