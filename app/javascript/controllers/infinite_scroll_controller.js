import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Loads the next page of products when the sentinel scrolls into view.
// The server responds with a turbo-stream that appends products and
// replaces this sentinel with the one for the following page.
export default class extends Controller {
  static values = { url: String }

  connect() {
    this.observer = new IntersectionObserver((entries) => {
      if (entries.some((entry) => entry.isIntersecting)) this.load()
    }, { rootMargin: "400px" })

    this.observer.observe(this.element)
  }

  disconnect() {
    this.observer?.disconnect()
  }

  async load() {
    if (this.loading) return
    this.loading = true
    this.observer.disconnect()

    try {
      const response = await fetch(this.urlValue, {
        headers: { Accept: "text/vnd.turbo-stream.html" }
      })
      if (!response.ok) throw new Error(`HTTP ${response.status}`)

      Turbo.renderStreamMessage(await response.text())
    } catch (error) {
      console.error("Could not load more products", error)
      this.element.innerHTML =
        '<span class="text-muted small">Could not load more products. Scroll to retry.</span>'
      this.loading = false
      this.observer.observe(this.element)
    }
  }
}
