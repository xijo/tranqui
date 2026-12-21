import { Controller } from "@hotwired/stimulus"

// Opens the dialog rendered into the "modal" frame and empties the frame when it closes.
export default class extends Controller {
  connect() {
    this.element.showModal()
  }

  close() {
    this.element.close()
  }

  // Without src, the frame loads the same URL again when the same card is opened twice.
  reset() {
    const frame = this.element.closest("turbo-frame")
    frame.removeAttribute("src")
    frame.replaceChildren()
  }
}
