import { Controller } from "@hotwired/stimulus"

// Inserts accented characters into the text field that had the focus last.
export default class extends Controller {
  connect() {
    this.lastInput = this.element.querySelector("input[type=text], textarea")
  }

  remember(event) {
    this.lastInput = event.target
  }

  // Accent buttons must not take the focus away from the text field.
  keepFocus(event) {
    event.preventDefault()
  }

  insert({ params: { char } }) {
    const input = this.lastInput
    if (!input) return
    const start = input.selectionStart ?? input.value.length
    const end = input.selectionEnd ?? start
    input.value = input.value.slice(0, start) + char + input.value.slice(end)
    input.setSelectionRange(start + 1, start + 1)
    input.focus()
    input.dispatchEvent(new Event("input", { bubbles: true }))
  }
}
