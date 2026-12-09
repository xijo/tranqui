# Vokabeltrainer

Spanisch-Vokabeltrainer ohne Gängelei: eigene Inhalte, Tippen statt Umdrehen, Lückentexte, beide Richtungen,
FSRS-Wiederholung – und ein MCP-Endpoint, damit Claude Karten anlegen kann.

## Stack

- **Server:** Node ≥ 22.18 (führt TypeScript direkt aus, kein Build), Express, SQLite (better-sqlite3), [ts-fsrs](https://github.com/open-spaced-repetition/ts-fsrs), MCP SDK
- **Client:** PWA in Vanilla-JS (`public/`), kein Build-Schritt

```
server/
  db.ts      Schema (cards, items = FSRS-Zustand je Richtung, review_log)
  cards.ts   Logik: CRUD, Session-Auswahl, Review, schwache Karten
  mcp.ts     MCP-Tools
  index.ts   REST-API, MCP-Endpoint, Static
public/
  app.js     UI (Üben, Karten, Hinzufügen)
  check.js   Antwortprüfung (Akzent / Artikel / Tippfehler tolerant)
```

## Starten

Lokal:

```bash
npm install
APP_TOKEN=$(openssl rand -hex 24) npm run dev
```

Auf dem Server:

```bash
echo "APP_TOKEN=$(openssl rand -hex 24)" > .env
docker compose up -d --build
```

Davor einen Reverse Proxy mit HTTPS setzen (Service Worker und Remote-MCP brauchen das), z.B. Caddy:

```
vokabeln.example.de {
  reverse_proxy 127.0.0.1:3000
}
```

Die Datenbank liegt in `./data/vokabel.db`. Backup heißt: die Datei kopieren (oder `sqlite3 data/vokabel.db ".backup backup.db"`).

## MCP anbinden

Der Endpoint ist zustandslos (Streamable HTTP). Es gibt zwei Wege zur Authentifizierung:

- **Claude Code / Clients mit Header-Support:**
  ```bash
  claude mcp add --transport http vokabeln https://vokabeln.example.de/mcp \
    --header "Authorization: Bearer <APP_TOKEN>"
  ```
- **claude.ai / Claude Desktop (Custom Connector):** URL `https://vokabeln.example.de/mcp/<APP_TOKEN>`.
  Das Token steckt dann in der URL, also sollte die URL nicht in Proxy-Access-Logs landen.

Tools: `add_cards`, `search_cards`, `list_tags`, `get_weak_cards`, `update_card`, `delete_card`.

Beispiel-Prompts:
- „Hier ist Seite 34 aus meinem Übungsheft [Foto]. Mach Vokabeln und für die Verben Lückentexte, Tag `lektion-6`.“
- „Schau dir meine schwachen Karten an und bau mir 10 neue Lückentexte zu den Verbformen, die ich verhaue.“

## Kartenformat

| Art | `es` | `de` |
|---|---|---|
| Vokabel | `el coche; el carro` (Alternativen mit `;`) | `das Auto` |
| Lückentext | `Ella {{es}} de Alemania y {{está}} en Madrid.` (Alternativen in der Lücke mit `\|`) | Übersetzung des Satzes |

Dazu kommen `hint` (wird beim Fragen gezeigt), `notes` (wird nach dem Antworten gezeigt) und `tags`.
Vokabeln werden in beide Richtungen abgefragt, abschaltbar pro Karte.

Schnell-Import in der App, eine Karte pro Zeile: `spanisch = deutsch | hinweis`

## Antwortprüfung

`correct` → Vorschlag *Gut* · `accent` / `article` / `typo` → Vorschlag *Schwer* · `wrong` → *Nochmal*.
Mit Enter übernimmst du den Vorschlag, mit 1–4 wählst du selbst, „Stimmt doch“ wertet die Antwort als richtig.
Bei Deutsch als Zielsprache zählt ein fehlender Artikel nicht als Fehler.

## Bewusst weggelassen

Streaks, Tagesziele, Push-Benachrichtigungen, Gamification. Fällige Karten sind ein Angebot: Die Session holt
standardmäßig 20, und es türmt sich nichts auf.

## Ideen für danach

- Offline-Reviews (Queue lokal in IndexedDB, Sync beim nächsten Online-Sein)
- TTS-Button (Web Speech API, `es-ES`)
- Konjugations-Karten (ein Verb → alle Personen abfragen)
- Export/Import als JSON oder Anki-CSV
