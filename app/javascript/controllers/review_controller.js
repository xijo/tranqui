import { Controller } from "@hotwired/stimulus"
import { check, worst, suggestRating, RESULT_LABEL } from "lib/answer_check"

const BADGE_CLASSES = {
  correct: "badge-success", accent: "badge-warning", article: "badge-warning",
  typo: "badge-warning", wrong: "badge-error", skipped: "badge-neutral",
}

// Checks the answer in the browser, reveals the solution and submits the rating (click, Enter or 1–4).
export default class extends Controller {
  static targets = ["ask", "askButton", "input", "answer", "badge", "gap", "yours", "rating", "rate", "override", "answerField", "resultField"]
  static values = { lang: String, separator: String }

  connect() {
    this.keydown = this.keydown.bind(this)
    document.addEventListener("keydown", this.keydown)
    this.askButtonTargets.forEach((button) => (button.disabled = false))
    this.inputTargets[0]?.focus()
  }

  disconnect() {
    document.removeEventListener("keydown", this.keydown)
  }

  check(event) {
    event.preventDefault()
    this.reveal("check")
  }

  // Enter in a verb table moves to the next form. The last one checks the answer.
  nextField(event) {
    const next = this.inputTargets[this.inputTargets.indexOf(event.target) + 1]
    if (!next) return
    event.preventDefault()
    next.focus()
  }

  dontKnow() {
    this.reveal("dontKnow")
  }

  uncover() {
    this.reveal("uncover")
  }

  reveal(mode) {
    if (this.revealed) return
    this.revealed = true

    const answers = this.inputTargets.map((input) => input.value)
    const checks = this.inputTargets.map((input) => check(input.value, input.dataset.expected, this.langValue, this.separatorValue))
    const result = mode === "uncover" ? "skipped" : mode === "dontKnow" ? "wrong" : worst(checks.map((c) => c.result))
    this.suggested = result === "skipped" ? null : suggestRating(result)

    this.answerFieldTarget.value = answers.join(" | ")
    this.resultFieldTarget.value = result
    this.badgeTarget.textContent = RESULT_LABEL[result]
    this.badgeTarget.classList.add(BADGE_CLASSES[result])
    this.showGaps(answers, checks)
    this.showOwnAnswer(answers[0], result)
    this.ratingButton(this.suggested)?.classList.add("ring-2", "ring-primary")
    this.overrideTarget.hidden = result === "correct" || result === "skipped"

    this.askTarget.hidden = true
    this.answerTarget.hidden = false
    this.ratingButton(this.suggested ?? 3).focus()
    this.dispatch("revealed")
  }

  showGaps(answers, checks) {
    this.gapTargets.forEach((gap, i) => {
      const correct = checks[i].result === "correct"
      gap.classList.add(...(correct ? ["bg-success/15", "text-success"] : ["bg-warning/20"]))
      gap.querySelector("[data-match]").textContent = checks[i].match
      const given = gap.querySelector("[data-given]")
      if (!correct && answers[i].trim()) {
        given.textContent = answers[i]
        given.hidden = false
      }
    })
  }

  showOwnAnswer(answer, result) {
    if (!this.hasYoursTarget || !answer.trim() || result === "correct") return
    this.yoursTarget.querySelector("s").textContent = answer
    this.yoursTarget.hidden = false
  }

  keydown(event) {
    if (!this.revealed || document.querySelector("dialog[open]") || event.metaKey || event.ctrlKey || event.altKey || event.target.matches?.("input, textarea")) return
    if (event.key === "Enter") {
      event.preventDefault()
      this.rate(this.suggested ?? 3)
    } else if (["1", "2", "3", "4"].includes(event.key)) {
      event.preventDefault()
      this.rate(Number(event.key))
    }
  }

  rate(rating) {
    if (this.submitting) return
    this.submitting = true
    this.ratingTarget.requestSubmit(this.ratingButton(rating))
  }

  ratingButton(rating) {
    return this.rateTargets.find((button) => Number(button.value) === rating)
  }
}
