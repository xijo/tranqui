import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["source"]

  select() {
    this.sourceTarget.select()
  }

  async copy(event) {
    const button = event.currentTarget
    try {
      await navigator.clipboard.writeText(this.sourceTarget.value)
      const original = button.innerHTML
      button.textContent = "Kopiert ✓"
      setTimeout(() => (button.innerHTML = original), 1500)
    } catch {
      this.select()
    }
  }
}
