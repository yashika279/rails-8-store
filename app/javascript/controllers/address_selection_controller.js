import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["card", "input", "indicator"]

  select(event) {
    if (event.type === "keydown") {
      if (!["Enter", " "].includes(event.key)) return
      event.preventDefault()
    }

    // Don't select a card when the user clicks Edit or Delete.
    if (event.target.closest("a, button, form")) return

    const selectedCard = event.currentTarget
    this.inputTarget.value = selectedCard.dataset.addressId

    this.cardTargets.forEach((card) => {
      const selected = card === selectedCard

      card.classList.toggle("border-primary", selected)
      card.classList.toggle("border-3", selected)
      card.setAttribute("aria-pressed", selected)

      const indicator = card.querySelector(
        '[data-address-selection-target="indicator"]'
      )

      indicator.classList.toggle("d-none", !selected)
    })
  }
}