import { Controller } from "@hotwired/stimulus"

// How long to wait for voices before a listening prompt falls back to showing the text.
const VOICE_TIMEOUT = 1500

// Reads the Spanish text with the browser's speech synthesis. Buttons stay hidden without a Spanish voice.
export default class extends Controller {
  static targets = ["button", "text"]
  static values = { text: String, auto: Boolean, prompt: Boolean }

  connect() {
    if (!("speechSynthesis" in window)) return this.noVoice()

    this.setup = this.setup.bind(this)
    speechSynthesis.addEventListener("voiceschanged", this.setup)
    this.setup()
    if (!this.voice) this.timeout = setTimeout(() => this.voice || this.noVoice(), VOICE_TIMEOUT)
  }

  disconnect() {
    clearTimeout(this.timeout)
    if (!("speechSynthesis" in window)) return
    speechSynthesis.removeEventListener("voiceschanged", this.setup)
    speechSynthesis.cancel()
  }

  setup() {
    if (this.voice || !(this.voice = spanishVoice())) return
    clearTimeout(this.timeout)
    this.buttonTargets.forEach((button) => (button.hidden = false))
    if (this.promptValue) this.speak()
  }

  speak() {
    if (!this.voice) return
    speechSynthesis.cancel()
    const utterance = new SpeechSynthesisUtterance(this.textValue)
    utterance.voice = this.voice
    utterance.lang = this.voice.lang
    utterance.rate = 0.9
    speechSynthesis.speak(utterance)
  }

  // Dispatched by the review controller when the solution shows.
  revealed() {
    if (this.autoValue && !this.promptValue) this.speak()
  }

  showText() {
    this.textTargets.forEach((text) => (text.hidden = false))
  }

  noVoice() {
    if (this.promptValue) this.showText()
  }
}

function spanishVoice() {
  const voices = speechSynthesis.getVoices()
  const lang = (voice) => voice.lang.replace("_", "-")
  return voices.find((voice) => lang(voice) === "es-ES") || voices.find((voice) => lang(voice).startsWith("es"))
}
