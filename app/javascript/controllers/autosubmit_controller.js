import { Controller } from "@hotwired/stimulus"

// Saves a settings form as soon as a field changes.
export default class extends Controller {
  submit() {
    this.element.requestSubmit()
  }
}
