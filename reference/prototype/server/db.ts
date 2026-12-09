import Database from "better-sqlite3";
import { mkdirSync } from "node:fs";
import { join } from "node:path";

const dataDir = process.env.DATA_DIR ?? join(process.cwd(), "data");
mkdirSync(dataDir, { recursive: true });

export const db = new Database(join(dataDir, "vokabel.db"));
db.pragma("journal_mode = WAL");
db.pragma("foreign_keys = ON");

db.exec(`
CREATE TABLE IF NOT EXISTS cards (
  id          INTEGER PRIMARY KEY,
  kind        TEXT NOT NULL CHECK (kind IN ('vocab','cloze')),
  es          TEXT NOT NULL,          -- vocab: "el coche; el carro" | cloze: "Yo {{tengo}} dos hermanos."
  de          TEXT NOT NULL,          -- vocab: "das Auto" | cloze: Übersetzung des Satzes
  hint        TEXT,                   -- z.B. "(tener)" oder "unregelmäßig"
  notes       TEXT,
  tags        TEXT NOT NULL DEFAULT ' ',  -- " verb lektion-4 " (Leerzeichen-gerahmt für LIKE)
  suspended   INTEGER NOT NULL DEFAULT 0,
  created_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  updated_at  TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
);

CREATE TABLE IF NOT EXISTS items (
  id             INTEGER PRIMARY KEY,
  card_id        INTEGER NOT NULL REFERENCES cards(id) ON DELETE CASCADE,
  dir            TEXT NOT NULL CHECK (dir IN ('es_de','de_es','cloze')),
  due            TEXT NOT NULL,
  stability      REAL NOT NULL DEFAULT 0,
  difficulty     REAL NOT NULL DEFAULT 0,
  elapsed_days   INTEGER NOT NULL DEFAULT 0,
  scheduled_days INTEGER NOT NULL DEFAULT 0,
  learning_steps INTEGER NOT NULL DEFAULT 0,
  reps           INTEGER NOT NULL DEFAULT 0,
  lapses         INTEGER NOT NULL DEFAULT 0,
  state          INTEGER NOT NULL DEFAULT 0,
  last_review    TEXT,
  UNIQUE (card_id, dir)
);
CREATE INDEX IF NOT EXISTS items_due ON items(due);

CREATE TABLE IF NOT EXISTS review_log (
  id          INTEGER PRIMARY KEY,
  item_id     INTEGER NOT NULL REFERENCES items(id) ON DELETE CASCADE,
  rating      INTEGER NOT NULL,
  answer      TEXT,
  result      TEXT,               -- correct | accent | typo | article | wrong | skipped
  reviewed_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
);
`);
