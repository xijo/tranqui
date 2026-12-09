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
      const label = button.textContent
      button.textContent = "Kopiert ✓"
      setTimeout(() => (button.textContent = label), 1500)
    } catch {
      this.select()
    }
  }
}
