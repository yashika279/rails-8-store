import { Controller } from "@hotwired/stimulus"

// Submits the surrounding form whenever an input changes (filters, sort, quantity).
export default class extends Controller {
  submit() {
    this.element.requestSubmit()
  }
}
