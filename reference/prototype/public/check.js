// Antwortprüfung: tolerant gegenüber Akzenten, Artikeln, Tippfehlern.
// Ergebnis-Rangfolge (beste zuerst):
export const RESULTS = ["correct", "accent", "article", "typo", "wrong"];

const ARTICLES = {
  es: ["el", "la", "los", "las", "un", "una", "unos", "unas"],
  de: ["der", "die", "das", "den", "dem", "ein", "eine", "einen"],
};

const stripAccents = (s) => s.normalize("NFD").replace(/[̀-ͯ]/g, "");
export const norm = (s) =>
  s.normalize("NFC").toLowerCase().replace(/[¿?¡!.,;:"'«»“”()\[\]]/g, " ").replace(/\s+/g, " ").trim();

function lev(a, b) {
  if (a === b) return 0;
  const m = a.length, n = b.length;
  let prev = Array.from({ length: n + 1 }, (_, j) => j);
  for (let i = 1; i <= m; i++) {
    const cur = [i];
    for (let j = 1; j <= n; j++)
      cur[j] = Math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
    prev = cur;
  }
  return prev[n];
}

/** "das Auto; der Wagen" → Varianten, auch ohne Klammerinhalt: "(sich) freuen" → "sich freuen", "freuen" */
export function variants(expected, sep = ";") {
  const out = new Set();
  for (const v of expected.split(sep)) {
    if (!v.trim()) continue;
    out.add(norm(v));
    out.add(norm(v.replace(/\([^)]*\)/g, " ")));
  }
  out.delete("");
  return [...out];
}

const dropArticle = (s, lang) => {
  const [first, ...rest] = s.split(" ");
  return ARTICLES[lang].includes(first) && rest.length ? rest.join(" ") : s;
};

function compareOne(given, exp, lang) {
  if (given === exp) return "correct";
  if (stripAccents(given) === stripAccents(exp)) return "accent";
  const g0 = dropArticle(given, lang), e0 = dropArticle(exp, lang);
  if (g0 !== given || e0 !== exp) {
    // Deutsch ist Muttersprache: fehlender Artikel zählt dort nicht als Fehler
    if (g0 === e0 && lang === "de") return "correct";
    if (g0 === e0 || stripAccents(g0) === stripAccents(e0)) return "article";
  }
  const a = stripAccents(given), b = stripAccents(exp);
  const d = lev(a, b);
  if ((b.length >= 4 && d <= 1) || (b.length >= 8 && d <= 2)) return "typo";
  return "wrong";
}

export function check(givenRaw, expected, lang, sep = ";") {
  const given = norm(givenRaw || "");
  if (!given) return { result: "wrong", match: expected.split(sep)[0].trim() };
  let best = "wrong", match = expected.split(sep)[0].trim();
  const raw = expected.split(sep).map((s) => s.trim()).filter(Boolean);
  for (const r of raw) {
    for (const v of variants(r, "\u0000")) {
      const res = compareOne(given, v, lang);
      if (RESULTS.indexOf(res) < RESULTS.indexOf(best)) { best = res; match = r; }
    }
  }
  return { result: best, match };
}

/** Lückentext parsen: "Yo {{tengo}} dos {{hermanos|hermanas}}." */
export function parseCloze(text) {
  const parts = [];
  const re = /\{\{(.+?)\}\}/g;
  let last = 0, m;
  while ((m = re.exec(text))) {
    if (m.index > last) parts.push({ text: text.slice(last, m.index) });
    parts.push({ gap: m[1] });
    last = re.lastIndex;
  }
  if (last < text.length) parts.push({ text: text.slice(last) });
  return parts;
}

export const worst = (results) =>
  results.reduce((w, r) => (RESULTS.indexOf(r) > RESULTS.indexOf(w) ? r : w), "correct");

/** Vorschlag für die FSRS-Bewertung (1 Again, 2 Hard, 3 Good, 4 Easy) */
export const suggestRating = (result) => ({ correct: 3, accent: 2, article: 2, typo: 2, wrong: 1 })[result] ?? 3;

export const RESULT_LABEL = {
  correct: "Richtig",
  accent: "Fast – Akzent fehlt",
  article: "Fast – Artikel",
  typo: "Fast – Tippfehler",
  wrong: "Leider falsch",
  skipped: "Aufgedeckt",
};
