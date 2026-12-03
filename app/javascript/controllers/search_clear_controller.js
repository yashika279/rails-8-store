import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Header search form. When the box is cleared (the browser's ✕ button, or the
// text is deleted and Enter is pressed) while results for a query are showing,
// reload the listing without that query. Other filters (category, price,
// rating, sort) are kept; "Clear all filters" in the sidebar removes those.
export default class extends Controller {
  static targets = ["input"]

  // Fired by the ✕ button (and by Enter in some browsers).
  clear() {
    if (this.isEmpty) this.visitWithoutQuery()
  }

  submit(event) {
    if (!this.isEmpty) return

    event.preventDefault()
    this.visitWithoutQuery()
  }

  get isEmpty() {
    return this.inputTarget.value.trim() === ""
  }

  visitWithoutQuery() {
    if (this.visiting) return

    const url = new URL(window.location.href)
    if (!url.searchParams.has("query") && url.pathname !== "/search") return

    url.searchParams.delete("query")
    url.searchParams.delete("exact")
    url.searchParams.delete("page")
    if (url.pathname === "/search") url.pathname = "/products"

    this.visiting = true
    Turbo.visit(url.toString())
  }
}
