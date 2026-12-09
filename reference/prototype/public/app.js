import { check, parseCloze, worst, suggestRating, RESULT_LABEL } from "./check.js";

// ---------- kleine Helfer ----------
const view = document.getElementById("view");
const modal = document.getElementById("modal");

function h(tag, attrs = {}, ...kids) {
  const el = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs ?? {})) {
    if (v == null || v === false) continue;
    if (k.startsWith("on")) el.addEventListener(k.slice(2).toLowerCase(), v);
    else if (k === "class") el.className = v;
    else if (k === "html") el.innerHTML = v;
    else el.setAttribute(k, v === true ? "" : v);
  }
  for (const c of kids.flat(Infinity)) if (c != null && c !== false) el.append(c instanceof Node ? c : String(c));
  return el;
}
const mount = (...nodes) => view.replaceChildren(...nodes);

const store = {
  get(k, d = null) { try { const v = localStorage.getItem(k); return v == null ? d : JSON.parse(v); } catch { return d; } },
  set(k, v) { try { localStorage.setItem(k, JSON.stringify(v)); } catch {} },
};

async function api(path, { method = "GET", body } = {}) {
  const res = await fetch("/api" + path, {
    method,
    headers: { Authorization: `Bearer ${store.get("token", "")}`, ...(body ? { "content-type": "application/json" } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  if (res.status === 401) { location.hash = "#login"; throw new Error("unauthorized"); }
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(data.error ?? res.statusText);
  return data;
}

function relTime(iso) {
  const min = (new Date(iso) - Date.now()) / 60000;
  if (min < 1) return "<1 Min";
  if (min < 60) return `${Math.round(min)} Min`;
  const hrs = min / 60;
  if (hrs < 24) return `${Math.round(hrs)} Std`;
  const d = hrs / 24;
  if (d < 30) return `${Math.round(d)} T`;
  if (d < 365) return `${(d / 30).toFixed(1).replace(".", ",").replace(",0", "")} Mon`;
  return `${(d / 365).toFixed(1).replace(".", ",").replace(",0", "")} J`;
}

const DIR_LABEL = { de_es: "Deutsch → Spanisch", es_de: "Spanisch → Deutsch", cloze: "Lückentext" };
const splitTags = (s) => s.split(/[\s,]+/).map((t) => t.trim()).filter(Boolean);

// Akzent-Tasten: fügen ins zuletzt fokussierte Feld ein
let lastInput = null;
document.addEventListener("focusin", (e) => { if (e.target.matches?.("input[type=text], textarea")) lastInput = e.target; });
function accentBar() {
  return h("div", { class: "accents" }, ..."áéíóúñü¿¡".split("").map((ch) =>
    h("button", {
      type: "button", tabindex: "-1",
      onmousedown: (e) => e.preventDefault(),
      onclick: () => {
        const el = lastInput; if (!el) return;
        const s = el.selectionStart ?? el.value.length, t = el.selectionEnd ?? s;
        el.value = el.value.slice(0, s) + ch + el.value.slice(t);
        el.setSelectionRange(s + 1, s + 1); el.focus();
        el.dispatchEvent(new Event("input"));
      },
    }, ch)));
}

// ---------- Router ----------
const routes = { login: loginView, home: homeView, session: sessionView, cards: cardsView, add: addView };
let currentSession = null;

function route() {
  const name = (location.hash.slice(1) || "home").split("?")[0];
  if (!store.get("token") && name !== "login") { location.hash = "#login"; return; }
  document.querySelectorAll("[data-nav]").forEach((a) => a.classList.toggle("active", a.dataset.nav === name));
  document.body.dataset.view = name;
  (routes[name] ?? homeView)();
}
window.addEventListener("hashchange", route);

// ---------- Login ----------
function loginView() {
  const input = h("input", { type: "password", placeholder: "APP_TOKEN", autocomplete: "current-password" });
  const msg = h("p", { class: "muted" });
  mount(h("section", { class: "card narrow" },
    h("h1", {}, "Anmelden"),
    h("p", { class: "muted" }, "Token aus der Server-Konfiguration (APP_TOKEN)."),
    h("form", {
      onsubmit: async (e) => {
        e.preventDefault();
        store.set("token", input.value.trim());
        try { await api("/stats"); location.hash = "#home"; }
        catch { msg.textContent = "Token stimmt nicht."; }
      },
    }, input, h("button", { class: "primary" }, "Los")),
    msg));
  input.focus();
}

// ---------- Home ----------
async function homeView() {
  mount(h("p", { class: "muted center" }, "…"));
  const [stats, tags] = await Promise.all([api("/stats"), api("/tags")]);
  const prefs = store.get("free", { mode: "free", tags: [], dirs: ["de_es", "es_de", "cloze"], limit: 20 });

  let primary;
  if (stats.due > 0) primary = h("button", { class: "primary big", onclick: () => start({ mode: "due" }) }, `Fällige üben · ${stats.due}`);
  else if (stats.new > 0) primary = h("button", { class: "primary big", onclick: () => start({ mode: "new", limit: 10 }) }, `Neue lernen · ${Math.min(stats.new, 10)}`);
  else if (stats.cards === 0) primary = h("a", { class: "button primary big", href: "#add" }, "Erste Karten anlegen");
  else primary = h("p", { class: "done-msg" }, "Nichts fällig. Üb frei, wenn du Lust hast – oder lass es.");

  const chip = (label, active, on) => h("button", { type: "button", class: "chip" + (active ? " on" : ""), onclick: on }, label);
  const rerender = () => { store.set("free", prefs); homeView(); };
  const toggle = (arr, v) => (arr.includes(v) ? arr.splice(arr.indexOf(v), 1) : arr.push(v));

  mount(
    h("section", { class: "hero" },
      h("div", { class: "stats" },
        h("div", {}, h("b", {}, stats.due), h("span", {}, "fällig")),
        h("div", {}, h("b", {}, stats.new), h("span", {}, "neu")),
        h("div", {}, h("b", {}, stats.reviewed_today), h("span", {}, "heute")),
      ),
      primary,
    ),
    h("section", { class: "card" },
      h("h2", {}, "Frei üben"),
      h("label", { class: "lbl" }, "Was"),
      h("div", { class: "chips" },
        ...[["free", "Zufällig"], ["weak", "Schwache"], ["new", "Neue"], ["due", "Fällige"]]
          .map(([m, l]) => chip(l, prefs.mode === m, () => { prefs.mode = m; rerender(); }))),
      h("label", { class: "lbl" }, "Richtung"),
      h("div", { class: "chips" },
        ...[["de_es", "DE → ES"], ["es_de", "ES → DE"], ["cloze", "Lückentext"]]
          .map(([d, l]) => chip(l, prefs.dirs.includes(d), () => { toggle(prefs.dirs, d); rerender(); }))),
      tags.length ? [
        h("label", { class: "lbl" }, "Tags ", h("span", { class: "muted" }, prefs.tags.length ? "(alle gewählten)" : "(keine = alle)")),
        h("div", { class: "chips" }, ...tags.map(({ tag, count }) =>
          chip(`${tag} ${count}`, prefs.tags.includes(tag), () => { toggle(prefs.tags, tag); rerender(); }))),
      ] : null,
      h("label", { class: "lbl" }, "Anzahl"),
      h("div", { class: "chips" }, ...[10, 20, 50].map((n) => chip(String(n), prefs.limit === n, () => { prefs.limit = n; rerender(); }))),
      h("button", { class: "primary", disabled: !prefs.dirs.length, onclick: () => start(prefs) }, "Starten"),
    ),
  );
}

async function start(opts) {
  const q = new URLSearchParams({ mode: opts.mode, limit: String(opts.limit ?? 20) });
  if (opts.tags?.length) q.set("tags", opts.tags.join(","));
  if (opts.dirs?.length) q.set("dirs", opts.dirs.join(","));
  const items = await api("/session?" + q);
  currentSession = { queue: items.map((i) => ({ ...i, requeued: 0 })), pos: 0, log: [] };
  location.hash = "#session";
}

// ---------- Session ----------
function sessionView() {
  const s = currentSession;
  if (!s) { location.hash = "#home"; return; }
  if (!s.queue.length) {
    mount(h("section", { class: "card center" }, h("p", {}, "Keine passenden Karten."), h("a", { class: "button", href: "#home" }, "Zurück")));
    return;
  }
  if (s.pos >= s.queue.length) return summary(s);
  ask(s, s.queue[s.pos]);
}

function progress(s) {
  return h("div", { class: "progress" }, h("div", { style: `width:${(s.pos / s.queue.length) * 100}%` }));
}

function metaRow(item, s) {
  return h("div", { class: "meta" },
    h("span", { class: "dir" }, DIR_LABEL[item.dir], item.state === "New" ? h("em", {}, " · neu") : null),
    h("span", { class: "tags" }, item.card.tags.join(" · ")),
    h("button", { class: "icon", title: "Karte bearbeiten", onclick: () => editCard(item.card.id, (c) => {
      for (const q of s.queue) if (q.card.id === c.id) q.card = c;
      if (c.suspended || c.deleted) { s.queue = s.queue.filter((q, i) => i < s.pos || q.card.id !== c.id); }
      sessionView();
    }) }, "✎"));
}

function ask(s, item) {
  const c = item.card;
  let inputs = [], promptEl;

  if (item.dir === "cloze") {
    const parts = parseCloze(c.es);
    promptEl = h("p", { class: "prompt cloze" }, ...parts.map((p) => {
      if (p.text != null) return p.text;
      const first = p.gap.split("|")[0];
      const inp = h("input", { type: "text", autocapitalize: "off", autocomplete: "off", autocorrect: "off", spellcheck: "false",
        size: String(Math.max(3, first.length + 1)), "aria-label": "Lücke" });
      inputs.push({ el: inp, expected: p.gap });
      return inp;
    }));
  } else {
    const shown = item.dir === "de_es" ? c.de : c.es;
    promptEl = h("p", { class: "prompt" }, shown.split(";").map((x) => x.trim()).join(" · "));
    const inp = h("input", { type: "text", class: "answer", autocapitalize: "off", autocomplete: "off", autocorrect: "off", spellcheck: "false",
      placeholder: item.dir === "de_es" ? "auf Spanisch …" : "auf Deutsch …", lang: item.dir === "de_es" ? "es" : "de" });
    inputs.push({ el: inp, expected: item.dir === "de_es" ? c.es : c.de });
  }

  const lang = item.dir === "es_de" ? "de" : "es";
  const submit = (mode) => {
    const answers = inputs.map((i) => i.el.value);
    const checks = inputs.map((i) => check(i.el.value, i.expected, lang, item.dir === "cloze" ? "|" : ";"));
    const result = mode === "skip" ? "skipped" : mode === "dunno" ? "wrong" : worst(checks.map((x) => x.result));
    reveal(s, item, { answers, checks, result });
  };

  const form = h("form", { class: "ask", onsubmit: (e) => { e.preventDefault(); submit("check"); } },
    promptEl,
    c.hint ? h("p", { class: "hint" }, c.hint) : null,
    item.dir === "cloze" ? h("p", { class: "translation" }, c.de) : inputs[0].el,
    lang === "es" ? accentBar() : null,
    h("div", { class: "actions" },
      h("button", { type: "button", class: "ghost", onclick: () => submit("dunno") }, "Weiß nicht"),
      h("button", { type: "button", class: "ghost", onclick: () => submit("skip") }, "Aufdecken"),
      h("button", { class: "primary" }, "Prüfen ↵")),
  );

  mount(progress(s), h("section", { class: "card session" }, metaRow(item, s), form));
  inputs[0].el.focus();
}

function reveal(s, item, { answers, checks, result }) {
  const c = item.card;
  const suggested = result === "skipped" ? null : suggestRating(result);
  let solution;

  if (item.dir === "cloze") {
    let gi = 0;
    solution = h("p", { class: "prompt cloze solved" }, ...parseCloze(c.es).map((p) => {
      if (p.text != null) return p.text;
      const ck = checks[gi], given = answers[gi++];
      const ok = ck.result === "correct";
      return h("span", { class: "gap " + (ok ? "ok" : "bad") },
        !ok && given.trim() ? h("s", {}, given) : null, ck.match);
    }));
  } else {
    const expected = item.dir === "de_es" ? c.es : c.de;
    solution = h("div", {},
      h("p", { class: "prompt small" }, item.dir === "de_es" ? c.de : c.es),
      h("p", { class: "solution" }, expected.split(";").map((x) => x.trim()).join(" · ")),
      answers[0].trim() && result !== "correct" ? h("p", { class: "yours" }, "Deine Antwort: ", h("s", {}, answers[0])) : null,
    );
  }

  const rate = async (rating) => {
    document.removeEventListener("keydown", onKey);
    s.log.push({ item, rating, result });
    try {
      await api("/review", { method: "POST", body: { item_id: item.item_id, rating, answer: answers.join(" | "), result } });
    } catch (e) { alert("Speichern fehlgeschlagen: " + e.message); }
    if (rating === 1 && item.requeued < 2) {
      s.queue.splice(Math.min(s.pos + 4, s.queue.length), 0, { ...item, requeued: item.requeued + 1, state: "Learning" });
    }
    s.pos++;
    sessionView();
  };

  const labels = { 1: "Nochmal", 2: "Schwer", 3: "Gut", 4: "Leicht" };
  const btns = [1, 2, 3, 4].map((r) =>
    h("button", { class: `rate r${r}` + (r === suggested ? " suggested" : ""), onclick: () => rate(r) },
      h("b", {}, labels[r]), h("small", { "data-r": r }, "")));

  api(`/items/${item.item_id}/preview`).then((p) => {
    for (const b of btns) { const sm = b.querySelector("small"); sm.textContent = relTime(p[sm.dataset.r]); }
  }).catch(() => {});

  const onKey = (e) => {
    if (modal.open || e.target.matches?.("input, textarea")) return;
    if (e.key === "Enter") { e.preventDefault(); rate(suggested ?? 3); }
    else if (["1", "2", "3", "4"].includes(e.key)) rate(Number(e.key));
  };
  setTimeout(() => document.addEventListener("keydown", onKey), 0);

  mount(progress(s), h("section", { class: "card session" },
    metaRow(item, s),
    h("div", { class: `badge ${result}` }, RESULT_LABEL[result]),
    solution,
    c.notes ? h("p", { class: "notes" }, c.notes) : null,
    h("div", { class: "rating" }, btns),
    result !== "correct" && result !== "skipped"
      ? h("button", { class: "ghost small", onclick: () => rate(3) }, "Stimmt doch – als richtig werten") : null,
  ));
  document.activeElement?.blur();
}

function summary(s) {
  const total = s.log.length;
  const right = s.log.filter((l) => l.rating >= 3).length;
  const wrong = s.log.filter((l) => l.rating === 1).map((l) => l.item.card);
  const uniq = [...new Map(wrong.map((c) => [c.id, c])).values()];
  currentSession = null;
  mount(h("section", { class: "card center" },
    h("h1", {}, "Fertig"),
    h("p", { class: "big-num" }, `${right} / ${total}`),
    h("p", { class: "muted" }, "auf Anhieb gewusst oder gut"),
    uniq.length ? h("div", { class: "left" },
      h("h3", {}, "Hat gehakt"),
      h("ul", { class: "plain" }, uniq.map((c) => h("li", {}, h("b", {}, c.es.replace(/\{\{(.+?)\}\}/g, (_, g) => g.split("|")[0])), " — ", c.de)))) : null,
    h("div", { class: "actions" },
      h("a", { class: "button", href: "#home" }, "Übersicht"),
      h("button", { class: "primary", onclick: () => start({ mode: "due" }) }, "Weiter üben")),
  ));
}

// ---------- Karte bearbeiten (Modal) ----------
async function editCard(id, onDone) {
  const c = await api(`/cards/${id}`);
  const f = {
    es: h("textarea", { rows: 2 }, c.es),
    de: h("textarea", { rows: 2 }, c.de),
    hint: h("input", { type: "text", value: c.hint ?? "" }),
    notes: h("textarea", { rows: 2 }, c.notes ?? ""),
    tags: h("input", { type: "text", value: c.tags.join(" ") }),
  };
  const dirs = c.items.map((i) => i.dir);
  const dirBox = (d, l) => h("label", { class: "check" }, h("input", { type: "checkbox", name: d, checked: dirs.includes(d) }), l);
  const dirRow = c.kind === "vocab" ? h("div", { class: "row" }, dirBox("de_es", "DE → ES"), dirBox("es_de", "ES → DE")) : null;
  const close = (result) => { modal.close(); if (result) onDone?.(result); };
  let delArmed = false;

  modal.replaceChildren(h("form", { method: "dialog", class: "edit", onsubmit: async (e) => {
    e.preventDefault();
    const body = { es: f.es.value, de: f.de.value, hint: f.hint.value, notes: f.notes.value, tags: splitTags(f.tags.value) };
    if (dirRow) body.directions = [...dirRow.querySelectorAll("input:checked")].map((x) => x.name);
    if (dirRow && !body.directions.length) return alert("Mindestens eine Richtung.");
    close(await api(`/cards/${id}`, { method: "PATCH", body }));
  } },
    h("h2", {}, c.kind === "cloze" ? "Lückentext" : "Vokabel", h("span", { class: "muted" }, ` #${c.id}`)),
    h("label", { class: "lbl" }, "Spanisch", c.kind === "cloze" ? h("span", { class: "muted" }, " – Lücken in {{…}}, Alternativen mit |") : null), f.es,
    h("label", { class: "lbl" }, c.kind === "cloze" ? "Übersetzung" : "Deutsch"), f.de,
    h("label", { class: "lbl" }, "Hinweis (sichtbar beim Fragen)"), f.hint,
    h("label", { class: "lbl" }, "Notiz (nach dem Antworten)"), f.notes,
    h("label", { class: "lbl" }, "Tags"), f.tags,
    dirRow,
    c.items.length ? h("p", { class: "muted small" }, c.items.map((i) =>
      `${DIR_LABEL[i.dir]}: ${i.reps}× geübt, ${i.lapses}× vergessen, fällig in ${relTime(i.due)}`).join(" · ")) : null,
    h("div", { class: "actions" },
      h("button", { type: "button", class: "ghost danger", onclick: async (e) => {
        if (!delArmed) { delArmed = true; e.target.textContent = "Wirklich löschen?"; return; }
        await api(`/cards/${id}`, { method: "DELETE" }); close({ ...c, deleted: true });
      } }, "Löschen"),
      h("button", { type: "button", class: "ghost", onclick: async () =>
        close(await api(`/cards/${id}`, { method: "PATCH", body: { suspended: !c.suspended } })) },
        c.suspended ? "Fortsetzen" : "Pausieren"),
      h("button", { type: "button", class: "ghost", onclick: () => close() }, "Abbrechen"),
      h("button", { class: "primary" }, "Speichern")),
  ));
  modal.showModal();
}

// ---------- Kartenliste ----------
async function cardsView() {
  let q = "", tag = null, offset = 0;
  const list = h("ul", { class: "cardlist" });
  const more = h("button", { class: "ghost", onclick: () => load(false) }, "Mehr laden");
  const count = h("span", { class: "muted" });
  const search = h("input", { type: "search", placeholder: "Suchen …", oninput: debounce(() => { q = search.value; load(true); }, 250) });
  const tags = await api("/tags");
  const tagChips = h("div", { class: "chips" }, ...tags.map(({ tag: t }) =>
    h("button", { type: "button", class: "chip", onclick: (e) => {
      tag = tag === t ? null : t;
      tagChips.querySelectorAll(".chip").forEach((b) => b.classList.toggle("on", b === e.currentTarget && tag));
      load(true);
    } }, t)));

  async function load(reset) {
    if (reset) { offset = 0; list.replaceChildren(); }
    const p = new URLSearchParams({ limit: "50", offset: String(offset) });
    if (q) p.set("q", q); if (tag) p.set("tags", tag);
    const res = await api("/cards?" + p);
    offset += res.cards.length;
    count.textContent = `${res.total} Karten`;
    for (const c of res.cards) list.append(row(c));
    more.hidden = offset >= res.total;
  }
  const row = (c) => {
    const li = h("li", { class: c.suspended ? "suspended" : "", onclick: () => editCard(c.id, (n) => {
      if (n.deleted) li.remove(); else li.replaceWith(row(n));
    }) },
      h("div", { class: "es" }, c.kind === "cloze" ? clozeDisplay(c.es) : c.es),
      h("div", { class: "de" }, c.de),
      h("div", { class: "sub" }, c.kind === "cloze" ? h("span", { class: "kind" }, "Lücke") : null,
        c.suspended ? h("span", { class: "kind" }, "pausiert") : null, c.tags.join(" · ")));
    return li;
  };

  mount(h("section", { class: "card" }, h("div", { class: "row between" }, h("h1", {}, "Karten"), count), search, tagChips, list, more));
  load(true);
}

const clozeDisplay = (s) => parseCloze(s).map((p) => (p.text != null ? p.text : h("u", {}, p.gap.split("|")[0])));
function debounce(fn, ms) { let t; return (...a) => { clearTimeout(t); t = setTimeout(() => fn(...a), ms); }; }

// ---------- Schnell hinzufügen ----------
/** Zeilenformat:  spanisch = deutsch   |   optional:  … = deutsch | hinweis  */
function parseLines(text) {
  return text.split("\n").map((raw) => raw.trim()).filter((l) => l && !l.startsWith("#")).map((line) => {
    const i = line.indexOf("=");
    if (i < 0) return { line, error: "kein =" };
    const es = line.slice(0, i).trim();
    const [de, hint] = line.slice(i + 1).split(/\s\|\s/).map((x) => x.trim());
    if (!es || !de) return { line, error: "Seite fehlt" };
    return { line, card: { es, de, hint: hint || undefined } };
  });
}

function addView() {
  const ta = h("textarea", { rows: 10, class: "mono", placeholder:
    "el perro = der Hund\nla casa = das Haus\nYo {{tengo}} dos hermanos. = Ich habe zwei Geschwister. | tener\nElla {{es}} de Alemania. = Sie ist aus Deutschland. | ser/estar" });
  const tags = h("input", { type: "text", placeholder: "z.B. lektion-5 verb", value: store.get("lastTags", "") });
  const preview = h("ul", { class: "preview" });
  const msg = h("p", { class: "muted" });
  const update = () => {
    const parsed = parseLines(ta.value);
    preview.replaceChildren(...parsed.map((p) => h("li", { class: p.error ? "err" : "" },
      p.error ? `✗ ${p.line} (${p.error})` : [
        h("span", { class: "kind" }, /\{\{/.test(p.card.es) ? "Lücke" : "Vokabel"), " ",
        /\{\{/.test(p.card.es) ? clozeDisplay(p.card.es) : p.card.es, " → ", p.card.de, p.card.hint ? h("em", {}, ` (${p.card.hint})`) : null,
      ])));
  };
  ta.addEventListener("input", update);

  mount(h("section", { class: "card" },
    h("h1", {}, "Karten hinzufügen"),
    h("p", { class: "muted" }, "Eine Karte pro Zeile: ", h("code", {}, "spanisch = deutsch"),
      ". Mit ", h("code", {}, "{{…}}"), " wird's ein Lückentext, ", h("code", {}, " | hinweis"), " am Ende ist optional. ",
      "Oder einfach Claude per MCP sagen: „Mach Karten aus Lektion 5“."),
    ta, accentBar(),
    h("label", { class: "lbl" }, "Tags für alle"), tags,
    preview,
    h("div", { class: "actions" }, h("button", { class: "primary", onclick: async () => {
      const cards = parseLines(ta.value).filter((p) => p.card).map((p) => ({ ...p.card, tags: splitTags(tags.value) }));
      if (!cards.length) return;
      store.set("lastTags", tags.value);
      try {
        const res = await api("/cards", { method: "POST", body: cards });
        msg.textContent = `${res.created.length} angelegt` + (res.skipped.length ? `, ${res.skipped.length} Duplikat(e) übersprungen: ${res.skipped.map((s) => s.es).join(", ")}` : "") + ".";
        ta.value = ""; update();
      } catch (e) { msg.textContent = "Fehler: " + e.message; }
    } }, "Anlegen")),
    msg,
  ));
  ta.focus();
}

// ---------- Start ----------
if ("serviceWorker" in navigator) navigator.serviceWorker.register("sw.js").catch(() => {});
route();
