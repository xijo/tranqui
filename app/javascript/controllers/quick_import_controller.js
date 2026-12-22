import { Controller } from "@hotwired/stimulus"

const CLOZE = /\{\{(.+?)\}\}/g
// Mirrors Card::Conjugation: "tener (presente): tengo, tienes, tiene, tenemos, tenéis, tienen"
const CONJUGATION = /^([^(){};:=]+?)\s*\(([^()]+)\)\s*:(.*)$/s
const PERSONS = 6

// Live preview of the quick import. Mirrors the parsing rules of app/models/quick_import.rb.
export default class extends Controller {
  static targets = ["input", "preview"]

  connect() {
    this.preview()
  }

  preview() {
    this.previewTarget.replaceChildren(...parseLines(this.inputTarget.value).map(renderLine))
  }
}

function parseLines(text) {
  return text.split("\n").map((raw) => raw.trim()).filter((line) => line && !line.startsWith("#")).map((line) => {
    const i = line.indexOf("=")
    if (i < 0) return { line, error: "kein =" }
    const es = line.slice(0, i).trim()
    const [de, hint] = line.slice(i + 1).split(/\s\|\s/).map((part) => part.trim())
    if (!es || !de) return { line, error: "Seite fehlt" }
    if (!/\{\{.+?\}\}/.test(es) && CONJUGATION.test(es)) {
      const forms = es.match(CONJUGATION)[3].split(",").map((form) => form.trim())
      if (forms.length !== PERSONS) return { line, error: `${forms.length} statt ${PERSONS} Formen` }
    }
    return { line, es, de, hint }
  })
}

function renderLine({ line, error, es, de, hint }) {
  const li = document.createElement("li")
  li.className = "py-0.5"
  if (error) {
    li.classList.add("text-error")
    li.textContent = `✗ ${line} (${error})`
    return li
  }
  const cloze = /\{\{.+?\}\}/.test(es)
  const kind = cloze ? "Lücke" : CONJUGATION.test(es) ? "Konjugation" : "Vokabel"
  const badge = element("span", kind, "badge badge-xs badge-soft mr-1.5")
  li.append(badge, ...clozeDisplay(es), ` → ${de}`)
  if (hint) li.append(element("em", ` (${hint})`, "text-base-content/60"))
  return li
}

// "Yo {{tengo|tenía}} dos." -> ["Yo ", <u>tengo</u>, " dos."]
function clozeDisplay(es) {
  return es.split(CLOZE).map((part, i) => (i % 2 ? element("u", part.split("|")[0].trim()) : part)).filter((part) => part !== "")
}

function element(name, text, className) {
  const el = document.createElement(name)
  el.textContent = text
  if (className) el.className = className
  return el
}
