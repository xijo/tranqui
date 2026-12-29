import { Controller } from "@hotwired/stimulus"

const THEMES = { light: "tranqui", dark: "tranqui-dark" }

// Applies the chosen light or dark mode right away, before the form saves it. Mirrors ApplicationHelper#color_theme.
export default class extends Controller {
  apply({ target: { value } }) {
    const root = document.documentElement
    if (THEMES[value]) root.dataset.theme = THEMES[value]
    else delete root.dataset.theme

    document.querySelectorAll("meta[name=theme-color][data-color-scheme]").forEach((meta) => {
      const scheme = meta.dataset.colorScheme
      meta.media = value === "system" ? `(prefers-color-scheme: ${scheme})` : (scheme === value ? "all" : "not all")
    })
  }
}
