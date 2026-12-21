import { Controller } from "@hotwired/stimulus"

// Two-step button: the first click changes the label, the second one goes through.
export default class extends Controller {
  static values = { label: String }

  confirm(event) {
    if (this.armed) return
    event.preventDefault()
    this.armed = true
    this.element.textContent = this.labelValue
  }
}
