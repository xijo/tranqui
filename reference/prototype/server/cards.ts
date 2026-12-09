import { createEmptyCard, fsrs, generatorParameters, Rating, State, type Card, type Grade } from "ts-fsrs";
import { db } from "./db.ts";

const scheduler = fsrs(generatorParameters({ enable_fuzz: true, request_retention: 0.9 }));

export type Kind = "vocab" | "cloze";
export type Dir = "es_de" | "de_es" | "cloze";

export interface CardInput {
  kind?: Kind;
  es: string;
  de: string;
  hint?: string | null;
  notes?: string | null;
  tags?: string[];
  /** nur vocab: welche Richtungen abgefragt werden (Default beide) */
  directions?: Array<"es_de" | "de_es">;
}

export interface CardRow {
  id: number; kind: Kind; es: string; de: string; hint: string | null; notes: string | null;
  tags: string; suspended: number; created_at: string; updated_at: string;
}

// ---------- Tags ----------
export const normTag = (t: string) => t.trim().toLowerCase().replace(/\s+/g, "-");
const packTags = (tags: string[] = []) => " " + [...new Set(tags.map(normTag).filter(Boolean))].join(" ") + " ";
const unpackTags = (s: string) => s.trim().split(/\s+/).filter(Boolean);

export function publicCard(row: CardRow, items?: ItemRow[]) {
  return {
    id: row.id, kind: row.kind, es: row.es, de: row.de, hint: row.hint, notes: row.notes,
    tags: unpackTags(row.tags), suspended: !!row.suspended,
    created_at: row.created_at, updated_at: row.updated_at,
    ...(items ? { items: items.map(publicItem) } : {}),
  };
}

// ---------- Items (FSRS-Zustand je Richtung) ----------
export interface ItemRow {
  id: number; card_id: number; dir: Dir; due: string; stability: number; difficulty: number;
  elapsed_days: number; scheduled_days: number; learning_steps: number; reps: number;
  lapses: number; state: number; last_review: string | null;
}

const publicItem = (i: ItemRow) => ({
  id: i.id, dir: i.dir, due: i.due, state: State[i.state], reps: i.reps, lapses: i.lapses,
  stability: Math.round(i.stability * 100) / 100, difficulty: Math.round(i.difficulty * 100) / 100,
});

const toFsrs = (i: ItemRow): Card => ({
  due: new Date(i.due), stability: i.stability, difficulty: i.difficulty,
  elapsed_days: i.elapsed_days, scheduled_days: i.scheduled_days, learning_steps: i.learning_steps,
  reps: i.reps, lapses: i.lapses, state: i.state as State,
  last_review: i.last_review ? new Date(i.last_review) : undefined,
});

const insertItem = db.prepare(`INSERT OR IGNORE INTO items (card_id, dir, due) VALUES (?, ?, ?)`);

function ensureItems(cardId: number, kind: Kind, directions?: Array<"es_de" | "de_es">) {
  const due = createEmptyCard(new Date()).due.toISOString();
  const dirs: Dir[] = kind === "cloze" ? ["cloze"] : (directions?.length ? directions : ["de_es", "es_de"]);
  for (const d of dirs) insertItem.run(cardId, d, due);
}

// ---------- Cards CRUD ----------
const insertCard = db.prepare(
  `INSERT INTO cards (kind, es, de, hint, notes, tags) VALUES (@kind, @es, @de, @hint, @notes, @tags)`
);

export function detectKind(es: string): Kind {
  return /\{\{.+?\}\}/.test(es) ? "cloze" : "vocab";
}

const alts = (s: string) => s.split(";").map((x) => x.trim().toLowerCase()).filter(Boolean);

/** Duplikat = gleicher Lückensatz, oder eine Vokabel-Alternative stimmt überein */
export function findDuplicate(es: string) {
  const mine = alts(es);
  for (const a of mine) {
    const rows = db.prepare(`SELECT * FROM cards WHERE lower(es) LIKE ?`).all(`%${a}%`) as CardRow[];
    const hit = rows.find((r) => alts(r.es).some((x) => mine.includes(x)));
    if (hit) return hit;
  }
  return undefined;
}

export const addCards = db.transaction((inputs: CardInput[], skipDuplicates = true) => {
  const created: ReturnType<typeof publicCard>[] = [];
  const skipped: { es: string; existing_id: number }[] = [];
  for (const c of inputs) {
    const es = c.es.trim(), de = c.de.trim();
    if (!es || !de) throw new Error(`Karte braucht es und de: ${JSON.stringify(c)}`);
    const kind = c.kind ?? detectKind(es);
    if (kind === "cloze" && !/\{\{.+?\}\}/.test(es)) throw new Error(`Lückentext ohne {{…}}: ${es}`);
    const dup = skipDuplicates ? findDuplicate(es) : undefined;
    if (dup) { skipped.push({ es, existing_id: dup.id }); continue; }
    const { lastInsertRowid } = insertCard.run({
      kind, es, de, hint: c.hint?.trim() || null, notes: c.notes?.trim() || null, tags: packTags(c.tags),
    });
    const id = Number(lastInsertRowid);
    ensureItems(id, kind, c.directions);
    created.push(getCard(id)!);
  }
  return { created, skipped };
});

export function getCard(id: number) {
  const row = db.prepare(`SELECT * FROM cards WHERE id = ?`).get(id) as CardRow | undefined;
  if (!row) return undefined;
  const items = db.prepare(`SELECT * FROM items WHERE card_id = ? ORDER BY dir`).all(id) as ItemRow[];
  return publicCard(row, items);
}

export function updateCard(id: number, patch: Partial<CardInput> & { suspended?: boolean }) {
  const row = db.prepare(`SELECT * FROM cards WHERE id = ?`).get(id) as CardRow | undefined;
  if (!row) return undefined;
  const es = patch.es?.trim() ?? row.es;
  const kind = patch.kind ?? (patch.es ? detectKind(es) : row.kind);
  db.prepare(`UPDATE cards SET kind=?, es=?, de=?, hint=?, notes=?, tags=?, suspended=?,
              updated_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE id=?`).run(
    kind, es, patch.de?.trim() ?? row.de,
    patch.hint !== undefined ? (patch.hint?.trim() || null) : row.hint,
    patch.notes !== undefined ? (patch.notes?.trim() || null) : row.notes,
    patch.tags ? packTags(patch.tags) : row.tags,
    patch.suspended !== undefined ? Number(patch.suspended) : row.suspended,
    id,
  );
  if (kind !== row.kind) {
    // Typwechsel: unpassende Items weg, passende anlegen
    db.prepare(`DELETE FROM items WHERE card_id = ? AND dir ${kind === "cloze" ? "!=" : "="} 'cloze'`).run(id);
  }
  if (kind !== row.kind || patch.directions) {
    if (patch.directions && kind === "vocab") {
      const keep = patch.directions;
      db.prepare(`DELETE FROM items WHERE card_id = ? AND dir NOT IN (${keep.map(() => "?").join(",")})`).run(id, ...keep);
    }
    ensureItems(id, kind, patch.directions);
  }
  return getCard(id);
}

export function deleteCard(id: number) {
  return db.prepare(`DELETE FROM cards WHERE id = ?`).run(id).changes > 0;
}

export function searchCards(opts: { q?: string; tags?: string[]; kind?: Kind; limit?: number; offset?: number }) {
  const where: string[] = [], args: unknown[] = [];
  if (opts.q) { where.push(`(es LIKE ? OR de LIKE ? OR notes LIKE ?)`); const q = `%${opts.q}%`; args.push(q, q, q); }
  for (const t of opts.tags ?? []) { where.push(`tags LIKE ?`); args.push(`% ${normTag(t)} %`); }
  if (opts.kind) { where.push(`kind = ?`); args.push(opts.kind); }
  const sql = `SELECT * FROM cards ${where.length ? "WHERE " + where.join(" AND ") : ""}
               ORDER BY id DESC LIMIT ? OFFSET ?`;
  const rows = db.prepare(sql).all(...args, opts.limit ?? 50, opts.offset ?? 0) as CardRow[];
  const total = (db.prepare(`SELECT count(*) n FROM cards ${where.length ? "WHERE " + where.join(" AND ") : ""}`)
    .get(...args) as { n: number }).n;
  return { total, cards: rows.map((r) => publicCard(r)) };
}

export function listTags() {
  const rows = db.prepare(`SELECT tags FROM cards`).all() as { tags: string }[];
  const counts = new Map<string, number>();
  for (const r of rows) for (const t of unpackTags(r.tags)) counts.set(t, (counts.get(t) ?? 0) + 1);
  return [...counts].map(([tag, count]) => ({ tag, count })).sort((a, b) => a.tag.localeCompare(b.tag));
}

// ---------- Session / Review ----------
export type Mode = "due" | "free" | "weak" | "new";

export interface SessionOpts {
  mode: Mode; tags?: string[]; dirs?: Dir[]; limit?: number; newLimit?: number;
}

export function session(o: SessionOpts) {
  const now = new Date().toISOString();
  const limit = Math.min(o.limit ?? 20, 200);
  const where = [`c.suspended = 0`], args: unknown[] = [];
  for (const t of o.tags ?? []) { where.push(`c.tags LIKE ?`); args.push(`% ${normTag(t)} %`); }
  if (o.dirs?.length) { where.push(`i.dir IN (${o.dirs.map(() => "?").join(",")})`); args.push(...o.dirs); }
  const base = `SELECT i.*, c.kind, c.es, c.de, c.hint, c.notes, c.tags, c.suspended, c.created_at, c.updated_at,
                i.id AS item_id, c.id AS cid
                FROM items i JOIN cards c ON c.id = i.card_id WHERE ${where.join(" AND ")}`;
  let rows: any[];
  switch (o.mode) {
    case "due": {
      const due = db.prepare(`${base} AND i.state != 0 AND i.due <= ? ORDER BY i.due LIMIT ?`).all(...args, now, limit);
      const room = Math.max(0, Math.min(o.newLimit ?? 10, limit - due.length));
      const fresh = room ? db.prepare(`${base} AND i.state = 0 ORDER BY c.id, i.dir LIMIT ?`).all(...args, room) : [];
      rows = [...due, ...fresh];
      break;
    }
    case "new":
      rows = db.prepare(`${base} AND i.state = 0 ORDER BY c.id, i.dir LIMIT ?`).all(...args, limit);
      break;
    case "weak":
      rows = db.prepare(`${base} AND i.reps > 0 ORDER BY i.lapses DESC, i.difficulty DESC, i.stability ASC LIMIT ?`)
        .all(...args, limit);
      break;
    case "free":
    default:
      rows = db.prepare(`${base} ORDER BY random() LIMIT ?`).all(...args, limit);
  }
  // beide Richtungen derselben Karte nicht direkt hintereinander
  rows = spreadSiblings(shuffle(rows));
  return rows.map((r) => ({
    item_id: r.item_id, dir: r.dir as Dir, state: State[r.state], due: r.due,
    card: publicCard({ ...r, id: r.cid } as CardRow),
  }));
}

function shuffle<T>(a: T[]) {
  for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; }
  return a;
}
function spreadSiblings<T extends { cid: number }>(a: T[]) {
  for (let i = 1; i < a.length; i++) {
    if (a[i].cid === a[i - 1].cid) {
      const j = a.findIndex((x, k) => k > i && x.cid !== a[i - 1].cid);
      if (j > 0) [a[i], a[j]] = [a[j], a[i]];
    }
  }
  return a;
}

const saveItem = db.prepare(`UPDATE items SET due=@due, stability=@stability, difficulty=@difficulty,
  elapsed_days=@elapsed_days, scheduled_days=@scheduled_days, learning_steps=@learning_steps,
  reps=@reps, lapses=@lapses, state=@state, last_review=@last_review WHERE id=@id`);

export const review = db.transaction((itemId: number, rating: Grade, answer?: string, result?: string) => {
  const item = db.prepare(`SELECT * FROM items WHERE id = ?`).get(itemId) as ItemRow | undefined;
  if (!item) throw new Error("item not found");
  const { card } = scheduler.next(toFsrs(item), new Date(), rating);
  saveItem.run({
    id: itemId, due: card.due.toISOString(), stability: card.stability, difficulty: card.difficulty,
    elapsed_days: card.elapsed_days, scheduled_days: card.scheduled_days, learning_steps: card.learning_steps,
    reps: card.reps, lapses: card.lapses, state: card.state, last_review: card.last_review?.toISOString() ?? null,
  });
  db.prepare(`INSERT INTO review_log (item_id, rating, answer, result) VALUES (?, ?, ?, ?)`)
    .run(itemId, rating, answer ?? null, result ?? null);
  return { item_id: itemId, due: card.due.toISOString(), state: State[card.state], scheduled_days: card.scheduled_days };
});

/** Vorschau: wann wäre die Karte bei welcher Bewertung wieder dran */
export function preview(itemId: number) {
  const item = db.prepare(`SELECT * FROM items WHERE id = ?`).get(itemId) as ItemRow | undefined;
  if (!item) return undefined;
  const now = new Date();
  const res = scheduler.repeat(toFsrs(item), now);
  const out: Record<string, string> = {};
  for (const g of [Rating.Again, Rating.Hard, Rating.Good, Rating.Easy] as Grade[]) out[g] = res[g].card.due.toISOString();
  return out;
}

export function weakCards(opts: { limit?: number; tags?: string[] } = {}) {
  const where = [`i.reps > 0`], args: unknown[] = [];
  for (const t of opts.tags ?? []) { where.push(`c.tags LIKE ?`); args.push(`% ${normTag(t)} %`); }
  const rows = db.prepare(`
    SELECT c.*, i.dir, i.lapses, i.difficulty, i.stability, i.reps,
      (SELECT group_concat(answer, ' | ') FROM (SELECT answer FROM review_log l
         WHERE l.item_id = i.id AND l.result NOT IN ('correct') AND l.answer IS NOT NULL
         ORDER BY l.reviewed_at DESC LIMIT 3)) AS recent_wrong_answers
    FROM items i JOIN cards c ON c.id = i.card_id
    WHERE ${where.join(" AND ")} AND (i.lapses > 0 OR i.difficulty > 6)
    ORDER BY i.lapses DESC, i.difficulty DESC LIMIT ?`).all(...args, opts.limit ?? 20) as any[];
  return rows.map((r) => ({
    ...publicCard(r), dir: r.dir, lapses: r.lapses, reps: r.reps,
    difficulty: Math.round(r.difficulty * 10) / 10, recent_wrong_answers: r.recent_wrong_answers,
  }));
}

export function stats() {
  const now = new Date().toISOString();
  const q = (sql: string, ...a: unknown[]) => (db.prepare(sql).get(...a) as { n: number }).n;
  const today = new Date(); today.setHours(0, 0, 0, 0);
  return {
    cards: q(`SELECT count(*) n FROM cards`),
    due: q(`SELECT count(*) n FROM items i JOIN cards c ON c.id=i.card_id WHERE c.suspended=0 AND i.state!=0 AND i.due<=?`, now),
    new: q(`SELECT count(*) n FROM items i JOIN cards c ON c.id=i.card_id WHERE c.suspended=0 AND i.state=0`),
    reviewed_today: q(`SELECT count(*) n FROM review_log WHERE reviewed_at >= ?`, today.toISOString()),
  };
}
