import { Controller } from "@hotwired/stimulus"

const STORAGE_KEY = "zurex_sidebar_collapsed"
const COLLAPSED_CLASS = "sidebar-collapsed"

// The collapsed (icon rail) state is a class on <html>, set before first paint by the
// inline script in the layout and styled with the `sidebar-collapsed:` Tailwind variant.
// This controller only flips that class, persists it and keeps ARIA state in sync.
export default class extends Controller {
  static targets = ["sidebar", "collapseButton", "mobileDrawer", "mobileBackdrop", "mobileButton"]

  connect() {
    this.setCollapsed(localStorage.getItem(STORAGE_KEY) === "true")
  }

  toggleCollapse() {
    const collapsed = !document.documentElement.classList.contains(COLLAPSED_CLASS)
    localStorage.setItem(STORAGE_KEY, String(collapsed))
    this.setCollapsed(collapsed)
  }

  openMobile() {
    this.setMobileOpen(true)
  }

  closeMobile() {
    this.setMobileOpen(false)
  }

  setCollapsed(collapsed) {
    document.documentElement.classList.toggle(COLLAPSED_CLASS, collapsed)
    if (this.hasSidebarTarget) this.sidebarTarget.dataset.collapsed = String(collapsed)
    if (this.hasCollapseButtonTarget) this.collapseButtonTarget.setAttribute("aria-expanded", String(!collapsed))
  }

  setMobileOpen(open) {
    if (this.hasMobileDrawerTarget) {
      this.mobileDrawerTarget.classList.toggle("-translate-x-full", !open)
      this.mobileDrawerTarget.classList.toggle("invisible", !open)
    }
    if (this.hasMobileBackdropTarget) this.mobileBackdropTarget.classList.toggle("hidden", !open)
    if (this.hasMobileButtonTarget) this.mobileButtonTarget.setAttribute("aria-expanded", String(open))
  }
}
