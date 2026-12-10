import ColorPicker from "@stimulus-components/color-picker"
import Pickr from "@simonwep/pickr"

// Stimulus Components color picker (Pickr) with the Zurex palette, no transparency and no
// "clear" (a stage always has a color). The hex text field stays editable and is what the form submits.
//
// Pickr runs with useAsButton, so it never replaces the button element: Turbo's page cache then
// restores a page whose markup still matches the targets, and disconnect() removes the popup.
export default class extends ColorPicker {
  connect() {
    const label = this.buttonTarget.getAttribute("aria-label")
    this.picker = Pickr.create({
      el: this.buttonTarget,
      useAsButton: true,
      theme: this.themeValue,
      default: this.inputTarget.value || "#64748B",
      lockOpacity: true,
      swatches: this.swatches,
      components: this.componentOptions,
      i18n: {
        "ui:dialog": "Seletor de cor",
        "btn:toggle": "Escolher cor",
        "btn:swatch": "Cor sugerida",
        "btn:last-color": "Usar a cor anterior",
        "btn:save": "Aplicar",
        "btn:cancel": "Cancelar",
        "aria:btn:save": "Aplicar e fechar",
        "aria:btn:cancel": "Cancelar e fechar",
        "aria:input": "Código hexadecimal da cor",
        "aria:palette": "Área de seleção de cor",
        "aria:hue": "Matiz"
      }
    })
    // Pickr labels the button "btn:toggle"; keep the page's more specific label (which stage).
    if (label) this.buttonTarget.setAttribute("aria-label", label)
    this.picker.on("save", this.onSave)
    this.picker.on("change", (color) => this.preview(color.toHEXA().toString()))
    this.picker.on("cancel", () => this.preview(this.inputTarget.value))
    this.preview(this.inputTarget.value)
  }

  disconnect() {
    this.picker?.destroyAndRemove()
    this.picker = null
  }

  onSave(color) {
    if (color) this.inputTarget.value = color.toHEXA().toString()
    this.preview(this.inputTarget.value)
    this.picker.hide()
  }

  // A palette swatch (data-color-picker-color-param) sets the color directly.
  pick({ params: { color } }) {
    this.inputTarget.value = color
    this.picker.setColor(color, true)
    this.preview(color)
  }

  // Typing a hex in the field moves the picker too.
  sync() {
    const value = this.inputTarget.value.trim()
    if (/^#[0-9a-fA-F]{6}$/.test(value)) {
      this.picker.setColor(value, true)
      this.preview(value)
    }
  }

  preview(hex) {
    if (/^#[0-9a-fA-F]{6}$/.test(hex)) this.buttonTarget.style.backgroundColor = hex
  }

  get componentOptions() {
    return {
      preview: true,
      hue: true,
      opacity: false,
      interaction: { input: true, save: true, cancel: true }
    }
  }

  // Same colors as CrmStage::PALETTE.
  get swatches() {
    return [
      "#323A6E", "#F26B35", "#64748B", "#6366F1", "#0EA5E9", "#14B8A6",
      "#10B981", "#84CC16", "#F59E0B", "#F43F5E", "#A855F7", "#EC4899"
    ]
  }
}
