import { Controller } from "@hotwired/stimulus"

// Product image gallery: hovering or clicking a thumbnail swaps the main image.
export default class extends Controller {
  static targets = ["main", "thumb"]

  show(event) {
    const thumb = event.currentTarget
    this.mainTarget.src = thumb.dataset.src

    this.thumbTargets.forEach((t) => {
      const active = t === thumb
      t.classList.toggle("active", active)
      t.setAttribute("aria-current", active)
    })
  }
}
