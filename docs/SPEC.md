# Vokabeltrainer – Spec für die Rails-App

Ziel: Den Node-Prototyp als ordentliche Rails-App neu bauen. Dazu kommen Benutzerkonten, saubere Persistenz, Tests und
Deployment auf einen eigenen Server. Der Prototyp war die fachliche Referenz. Er ist nur noch in der Git-Historie bis
Commit `77cc177` (`reference/prototype/`: `server/cards.ts`, `server/mcp.ts`, `public/app.js`, `public/check.js`).

## Produktprinzipien (nicht verhandelbar)

1. **Keine Gängelei, aber sichtbarer Fortschritt.** Keine Streaks, keine Tagesziele, keine Badges, keine Zähler, die ein
   schlechtes Gewissen machen („247 Karten überfällig“). Die Motivation kommt von innen. Fortschritt zu sehen ist aber erwünscht:
   wo ich stehe, wo ich weitermachen kann, wie eine Lektion von neu zu sicher wird (pro Lektion, als Übersicht, als Verlauf).
   Push-Nachrichten gibt es nur als Erinnerung, die der Nutzer selbst einschaltet (siehe Erinnerungen), ohne Zahlen. Fällige Karten sind ein Angebot. Standardmäßig holt eine Session 20 Karten.
2. **Selbst schreiben statt umdrehen.** Jede Abfrage ist ein Eingabefeld. „Aufdecken“ gibt es nur als Ausweg.
3. **Eigene Inhalte, schnell rein.** Schnell-Import per Textzeilen und MCP-Tools für Claude.
4. **Tolerant prüfen, ehrlich bewerten.** Ein fehlender Akzent, ein falscher Artikel oder ein Tippfehler zählt als „fast“ und
   führt zum Vorschlag *Schwer*. Der Nutzer kann immer übersteuern („Stimmt doch“, Tasten 1–4).
5. **Ruhige, schnelle UI.** Mobile first, eine Hand, wenig Chrome.

## Stack

- Rails 8.x, Ruby 3.4+, **SQLite** für alle Umgebungen (Solid Queue/Cache/Cable sind ok, wenn du sie brauchst)
- Hotwire (Turbo + Stimulus), importmap, Propshaft. **Kein** Node-Build
- UI: Tailwind 4 (`tailwindcss-rails`, Standalone-Binary) mit daisyUI 5, Icons von OpenMoji
- Service-Layer: Interactors (Gem `interactor`)
- Auth: `bin/rails generate authentication` (Rails-8-Generator). Registrierung selbst ergänzen (siehe unten)
- Tests: RSpec mit FactoryBot, nur Ruby-Specs (Model, Interactor, Request), keine Browser-Tests
- Deployment: Kamal 2 auf eigenen Server, SQLite in einem persistenten Volume (`storage/`)
- UI-Sprache Deutsch, Code und Kommentare auf Englisch

### FSRS – Entscheidung vor dem Start treffen

Das Scheduling muss FSRS sein, mit Parität zum Prototyp (`ts-fsrs`, retention 0.9, fuzz an, Learning-Steps Default).
Prüfe in dieser Reihenfolge und entscheide mit kurzer Begründung:

1. `fsrs_ruby`: Port von ts-fsrs v6, laut README gegen TS kreuzvalidiert. Rails-8-Kompatibilität prüfen.
2. `nagori-fsrs`: Ruby-Bindings für fsrs-rs (FSRS-6), mit Prebuilds. Prüfen, ob es Prebuilds für die Server-Plattform gibt.
3. `fsrs` (rb-fsrs): Die letzte Version pinnt `activesupport ~> 7.0` und kollidiert damit mit Rails 8. Nur nehmen,
   wenn es eine neuere, kompatible Version gibt.
4. Fallback: eine eigene schmale Implementierung in `app/models/scheduler/`, portiert aus ts-fsrs.

Egal welche Variante: Kapsle sie hinter einem eigenen Interface (`Scheduler.next(item_state, rating, now)` →
neuer Zustand, `Scheduler.preview(item_state, now)` → Fälligkeit je Rating). Schreib **Golden Tests** mit
festen Zeitpunkten, die Stabilität, Schwierigkeit und Fälligkeit über eine Review-Folge festhalten. Die Referenzwerte
erzeugst du mit dem Prototyp oder direkt mit ts-fsrs (Fuzz dafür aus).

### MCP

Nimm das offizielle Gem `mcp` (modelcontextprotocol/ruby-sdk, ≥ 1.0). Binde es über einen **Controller** ein
(nicht per `mount`), damit Auth und `server_context: { user: }` pro Request sauber gesetzt sind. Zustandslos,
nur POST, JSON-Antworten. Lies die Rails-Doku des SDK und das Beispiel in `examples/rails`.

## Datenmodell

Alle fachlichen Daten sind strikt nach `user` gescoped. Kein Query ohne `Current.user`.

```
users              email, password_digest                    (Generator)
                   admin, reminder_rhythm (off|daily|every_other_day|weekdays), reminder_weekdays (json: 0–6),
                   reminder_time, time_zone, last_reminded_at, speak_answers (bool), color_scheme (system|light|dark)
push_subscriptions user_id, endpoint (unique), p256dh, auth, user_agent, timestamps
sessions           user_id, ip_address, user_agent           (Generator)
api_tokens         user_id, name, token_digest, last_used_at, created_at
                   – Token wird nur einmal im Klartext angezeigt, gespeichert wird ein SHA256-Digest

lessons            user_id, title (unique pro user), description, position, timestamps,
                   share_token (unique), shared_at, listed_at, source_lesson_id, synced_at   – Teilen und Abo
lesson_cards       lesson_id, card_id, source_card_id, unique [lesson_id, card_id] – eine Karte kann in mehreren Lektionen sein
lesson_exclusions  lesson_id, source_card_id, created_at, unique [lesson_id, source_card_id] – im Abo herausgenommen
cards              user_id, kind (vocab|cloze|conjugation), es, de, hint, notes, suspended (bool), timestamps,
                   source_card_id, edited_locally_at   – Kopie aus einer abonnierten Lektion
tags               user_id, name (normalisiert: lowercase, Leerzeichen → "-"), unique [user_id, name]
card_tags          card_id, tag_id
review_items       card_id, direction (es_de|de_es|cloze|conjugation), due, stability, difficulty, elapsed_days,
                   scheduled_days, learning_steps, reps, lapses, state, last_review_at,
                   unique [card_id, direction], index on due
review_logs        review_item_id, rating (1–4), answer, result (correct|accent|article|typo|wrong|skipped), reviewed_at,
                   state_after, stability_after   – Zustand nach dem Review, für den Verlauf
study_sessions     user_id, mode, filter (json: tags, directions), queue (json: Array<review_item_id>),
                   position, requeue_counts (json), finished_at
```

Regeln, die aus dem Prototyp übernommen werden:
- **Art automatisch erkennen:** Enthält `es` `{{…}}`, ist es ein Lückentext. Hat es die Form `verb (zeit): …`, ist es eine
  Konjugationstabelle, sonst eine Vokabel.
- **Formate:** Vokabel `es`/`de` mit Alternativen, getrennt durch `;` (`el coche; el carro`). Lückentext `Ella {{es}} de Alemania y {{está}} en Madrid.`,
  Alternativen in der Lücke mit `|`. Bei Lückentexten ist `de` die Satzübersetzung.
- **Review-Items:** Eine Vokabel bekommt `de_es` und `es_de` (pro Karte abwählbar), ein Lückentext genau ein `cloze`. Wechselt die
  Art bei einer Bearbeitung, werden die Items angepasst.
- **Duplikate:** Eine Karte gilt als Duplikat, wenn eine `;`-Alternative der neuen Karte mit einer Alternative einer bestehenden
  Karte übereinstimmt (case-insensitive). Beim Import werden Duplikate übersprungen und gemeldet.
- `hint` ist beim Fragen sichtbar, `notes` erst nach dem Antworten.

## Funktionen

### Üben
- **Startseite:** drei Kacheln (fällig / neu / heute geübt) und ein Primär-Button: „Fällige üben · N“, sonst „Neue
  lernen · ≤10“, sonst ein ruhiger Text („Nichts fällig. Üb frei, wenn du Lust hast – oder lass es.“).
- **Frei üben:** Modus (Zufällig / Schwache / Neue / Fällige), Richtungen (DE→ES, ES→DE, Lückentext), Tags
  (Mehrfachauswahl, alle gewählten müssen passen), Anzahl (10/20/50). Die letzte Auswahl wird pro Nutzer gespeichert.
- **Auswahl der Items** wie in `session()` im Prototyp: beim Modus *Fällig* zuerst die fälligen Nicht-Neuen, mit neuen
  Karten auffüllen (max. 10); *Schwache* sortiert nach lapses desc, difficulty desc, stability asc; dann mischen und die beiden Richtungen
  derselben Karte nicht direkt hintereinander.
- **StudySession** wird serverseitig gespeichert und überlebt einen Reload. Bei „Nochmal“ kommt das Item 4 Positionen
  später erneut dran, höchstens 2× pro Session.
- **Ablauf pro Karte (Turbo Frame):**
  1. *Fragen:* Richtungslabel, Tags, ✎-Button. Prompt (bei mehreren Alternativen mit „ · “ verbunden), Hinweis,
     Eingabefeld bzw. Inline-Lücken (Breite passend zur Lösung), bei Lückentexten die Übersetzung.
     Auf Desktop eine Akzent-Leiste (á é í ó ú ñ ü ¿ ¡), auf Touch-Geräten ausgeblendet. Buttons: Weiß nicht / Aufdecken /
     Prüfen ↵.
  2. *Prüfen* passiert **clientseitig** (Stimulus, `check.js` als ES-Modul portiert), damit es sofort reagiert.
  3. *Auflösung:* Badge (Richtig / Fast – Akzent fehlt / Fast – Artikel / Fast – Tippfehler / Leider falsch /
     Aufgedeckt), Lösung, die eigene falsche Antwort durchgestrichen. Bei Lückentexten der Satz mit richtigen (grün) bzw.
     korrigierten Lücken. Danach Notiz, vier Rating-Buttons mit Intervall-Vorschau (serverseitig vorberechnet, als
     data-Attribute eingebettet) und dem Vorschlag hervorgehoben. „Stimmt doch – als richtig werten“ → Gut.
     Enter übernimmt den Vorschlag, 1–4 setzt direkt.
  4. Das Rating geht per Turbo an den Server, der antwortet mit der nächsten Karte im Frame.
- **Ende:** „x / y gut“ und die Liste der Karten, die gehakt haben, dazu „Übersicht“ und „Weiter üben“.
- **✎ in der Session:** Modal zum Bearbeiten (alle Felder, Tags, Richtungen) mit Pausieren und Löschen (zweistufig,
  kein `confirm()`). Danach geht es mit der aktualisierten Karte weiter, eine pausierte oder gelöschte Karte fliegt aus der Queue.

### Lektionen
- Eine Lektion ist eine benannte Sammlung von Karten (ein Buchkapitel, ein Thema wie „Por y para“). Tags bleiben lose
  Labels (Wortart, Thema). Eine Karte kann in mehreren Lektionen sein, der Lernstand gehört zur Karte.
- **Status** pro Karte: *neu* (noch nie geübt), *sicher* (alle Richtungen im Review mit Stabilität ≥ 21 Tagen), sonst
  *im Lernen*. Pausierte Karten zählen nicht.
- Tab „Lektionen“: Liste mit Titel, Beschreibung, Fortschrittsbalken (neu / im Lernen / sicher) und „zuletzt geübt“.
  Reihenfolge mit Hoch/Runter. „Neue Lektion“ oder „Aus Tag anlegen“ (übernimmt die Karten eines Tags, der Tag bleibt).
- Lektionsseite: Status, Üben-Buttons wie auf der Startseite (fällig → neu → ruhiger Text), nur für diese Lektion,
  „Frei üben“ mit der Lektion vorausgewählt, „Karten hinzufügen“ und die Kartenliste.
- Startseite: unter dem Primär-Button ein ruhiger Link „Weiter mit …“ zur zuletzt geübten Lektion, die noch neue oder
  lernende Karten hat.
- Frei üben, Kartenliste und Schnell-Import bekommen eine Lektion zur Auswahl, das Bearbeiten-Modal Checkboxen.
  Beim Import werden übersprungene Duplikate trotzdem der Lektion zugeordnet.
- JSON-Export und -Import tragen pro Karte `lessons` (Titel).

### Teilen & Abonnieren
- Auf der Lektionsseite „Teilen“: erzeugt einen Link `/l/:token` zum Kopieren. „Nicht mehr teilen“ macht den Link ungültig.
  Ein Hinweis sagt, dass Hinweise und Notizen der Karten mitgeteilt werden. Abonnierte Lektionen lassen sich nicht weiterteilen.
- Eine geteilte Lektion lässt sich zusätzlich „In der Liste zeigen“ (Opt-in, auch wieder herausnehmen): Angemeldete
  Nutzer finden sie dann unter „Geteilte Lektionen“ (`/l`, verlinkt im Tab Lektionen), neueste zuerst, mit Titel,
  Beschreibung und Zahl der Karten, ohne Autor und ohne Abo-Zahlen. Eigene und schon abonnierte sind markiert bzw.
  ausgeblendet. „Nicht mehr teilen“ nimmt sie auch aus der Liste. Der Link funktioniert unabhängig davon.
- Vorschau unter dem Link, auch ohne Anmeldung: Titel, Beschreibung, Zahl der Karten und die ersten 10 Karten. Kein Name
  des Autors, keine Zahl der Abos. Ohne Anmeldung „Anmelden zum Abonnieren“, danach geht es zurück zur Vorschau.
- „Abonnieren“ legt eine eigene Lektion an (bei gleichem Titel mit „(2)“) und kopiert die Karten ohne Tags, mit eigenem
  Lernstand. Hat man eine Karte schon (Duplikat), kommt die eigene in die Lektion und bleibt unverändert.
- Abos folgen der Quelle, stündlich und beim Öffnen der Lektion (wenn der letzte Abgleich über 10 Minuten her ist): neue
  Karten kommen dazu, Änderungen an es, de, Hinweis, Notiz und Richtungen werden übernommen, solange man die Kopie nicht
  selbst geändert hat. Karten, die aus der Quelle fliegen, verlassen die Lektion, bleiben aber mit Lernstand erhalten.
  Eigene Karten in einer abonnierten Lektion bleiben. Nimmt man eine Karte aus dem Abo heraus oder löscht sie, kommt sie
  nicht wieder. Die Lektionsseite zeigt dann „N Karten der Quelle hast du herausgenommen“ mit „Wieder aufnehmen“.
- Wird die Quelle nicht mehr geteilt oder gelöscht, bleibt das Abo mit allen Karten und zeigt „wird nicht mehr aktualisiert“.

### Fortschritt
- Seite „Fortschritt“, verlinkt unter den Kacheln der Startseite (kein eigener Tab).
- Gesamtstatus über alle aktiven Karten (neu / im Lernen / sicher, wie bei den Lektionen), darunter jede Lektion mit
  Balken, die zuletzt geübte zuerst.
- Verlauf der letzten 12 Wochen (Montag bis Sonntag, Zeitzone des Nutzers): Wiederholungen pro Woche und Richtungen, die in
  der Woche sicher geworden sind. Schlichte SVG-Balken, leere Wochen bleiben leer. Keine Vergleiche, keine Ziele, keine
  Lücken-Markierung.

### Sprachausgabe
- Web Speech API mit einer `es-ES`-Stimme, komplett im Browser. Ohne passende Stimme wird nichts angezeigt.
- Lautsprecher-Button in der Auflösung neben der Lösung. Er liest den spanischen Text, bei Lückentexten den ganzen Satz
  mit den Lösungen. Vor dem Antworten wird nichts vorgelesen, damit die Lösung nicht verraten wird.
- Einstellung „Lösung automatisch vorlesen“ (`speak_answers`, aus beim Start).
- **Hörmodus:** in „Frei üben“ die Richtung „Hören (ES→DE)“. Sie nutzt die `es_de`-Items, spielt `es` ab und blendet den
  Text aus. Buttons: Nochmal hören / Text zeigen (als Ausweg wie „Aufdecken“) / Prüfen ↵.

### Antwortprüfung
`reference/prototype/public/check.js` 1:1 portieren, inklusive dieser Regeln: Normalisierung (lowercase, NFC,
Satzzeichen ¿?¡!.,;: entfernen, Whitespace zusammenfassen), Varianten mit und ohne Klammerinhalt (`(sich) freuen`),
Artikel-Toleranz (es: el/la/los/las/un/una/unos/unas, de: der/die/das/den/dem/ein/eine/einen). Mit Deutsch als
Zielsprache gilt ein fehlender Artikel als **richtig**. Tippfehler: Levenshtein ≤1 ab 4 Zeichen, ≤2 ab 8 Zeichen
(ohne Akzente). Bei Lückentexten zählt das schlechteste Ergebnis der Lücken. Referenzfälle:

| Eingabe | Erwartet | Ergebnis |
|---|---|---|
| `carro` | `el coche; el carro` | article |
| `la coche` | `el coche` | article |
| `el cafe` | `el café` | accent |
| `Auto` | `das Auto` (Ziel de) | correct |
| `freuen` | `(sich) freuen` | correct |
| `hermnos` | `hermanos` | typo |
| `¿Cómo estás?` | `cómo estás` | correct |
| `esta` | Lücke `está` | accent |

### Karten verwalten
- Liste mit Suche (es/de/notes), Tag-Filter und Pagination (Turbo). Lückentexte werden mit unterstrichener Lösung
  dargestellt, pausierte Karten ausgegraut. Ein Klick öffnet das Bearbeiten-Modal.
- **Schnell-Import:** Textarea, eine Karte pro Zeile `spanisch = deutsch | hinweis` (nur das erste `=` trennt,
  `" | "` mit Leerzeichen trennt den Hinweis ab, Zeilen mit `#` sind Kommentare). Tags gelten für alle Zeilen. Live-Vorschau
  (Stimulus), die zeigt, ob eine Zeile Vokabel, Lückentext oder fehlerhaft ist. Ergebnis: „N angelegt, M Duplikate übersprungen: …“.
- Export und Import des gesamten Bestands als JSON (Karten mit Tags, ohne Lernstand oder optional mit).

### Konten
- Login und Logout sowie Passwort-Reset aus dem Generator.
- **Registrierung:** ein eigener Controller, offen für alle. Ein neues Konto wartet auf Freischaltung (`users.approved_at`)
  und sieht bis dahin nur eine Warteseite und „Abmelden“. Admins bekommen eine Push-Nachricht und schalten in der
  Verwaltung frei oder lehnen ab (löscht das Konto). Mit Einladungslink (`invitations`: Token, Notiz, Ablauf, verbraucht)
  ist das Konto sofort freigeschaltet. Admin wird nur das erste Konto mit einer Einladung von der Konsole
  (`bin/rails invitations:create`). Eine Mail bei Freischaltung kommt mit SMTP.
- **Einstellungen:** API-Tokens anlegen und widerrufen (Name, zuletzt benutzt). Der Token wird nur beim Erzeugen angezeigt,
  zusammen mit der fertigen MCP-Konfiguration als JSON (`mcpServers`-Format) und der geheimen URL für claude.ai.
- **Darstellung:** „Wie das Gerät“ (Standard), „Hell“ oder „Dunkel“. Gilt pro Konto und sofort, ohne Neuladen.
  Abgemeldete Seiten folgen immer dem Gerät.

- **SMTP** für Passwort-Reset und Einladungsmails. Die Einladung kann per Mail gehen oder als Link kopiert werden.
- **Admin-Ansicht** (Einstellungen → Verwaltung): wartende Anmeldungen, Nutzer (E-Mail, angelegt, Karten,
  zuletzt geübt) und Einladungen. Der Admin schaltet frei oder lehnt ab, legt Einladungen an und zieht sie zurück und
  sperrt und entsperrt Nutzer. Wartende Anmeldungen zeigt ein Badge an „Einstellungen“. Ein gesperrter Nutzer kann sich nicht
  anmelden und verliert Sessions, API-Tokens, Push-Geräte und offene Einladungen. Karten und Lernstand bleiben.

### Erinnerungen
- Aus beim Start. Der Nutzer schaltet sie in den Einstellungen pro Gerät ein (Web Push, VAPID, Gem `web-push`).
  Auf dem iPhone geht das nur in der installierten PWA. Die Einstellung zeigt das, wenn Push nicht verfügbar ist.
- **Rhythmus:** täglich, jeden zweiten Tag oder an gewählten Wochentagen (Mehrfachauswahl, ein Tag ergibt wöchentlich),
  dazu eine Uhrzeit. Die Zeitzone kommt beim Einschalten aus dem Browser.
- Keine Erinnerung, wenn der Nutzer an dem Tag schon geübt hat. „Jeden zweiten Tag“ erinnert nur, wenn am Vortag weder
  erinnert noch geübt wurde.
- Ein fester, ruhiger Text ohne Zahlen („Lust auf ein paar Karten?“). Ein Tipp öffnet die Startseite.
- Ein wiederkehrender Job (Solid Queue, alle 15 Minuten) verschickt fällige Erinnerungen. Abgelaufene Subscriptions
  (HTTP 404/410) werden gelöscht.
- Ausschalten mit einem Klick, auch über einen Link in der Nachricht.

### MCP-Server (`/mcp`)
Die Tools werden mit Beschreibungen und Schemas **wie im Prototyp** (`server/mcp.ts`) übernommen, Feldbeschreibungen inklusive. Die sind für Claude
wichtig. Alle Tools arbeiten nur auf den Daten des Token-Besitzers.

- `add_cards(cards[])`, max. 200, Duplikate überspringen und melden
- `search_cards(q?, tags?, kind?, limit?)`
- `list_tags()`, inklusive Statistik (fällig / neu / heute)
- `get_recent_mistakes(days?, limit?)`: Reviews mit Ergebnis falsch, fast oder aufgedeckt, mit der eigenen Antwort.
  Damit kann Claude gezielte Übungssätze schreiben.
- `get_weak_cards(limit?, tags?)`, inklusive der letzten 3 falschen Antworten pro Item
- `update_card(id, …)` und `delete_card(id)`
- `list_lessons()` mit Anzahl Karten, Status (neu / im Lernen / sicher) und zuletzt geübt
- `create_lesson(title?, description?, from_tag?)`, `update_lesson(id, …)`, `delete_lesson(id)` (Karten bleiben)
- `add_to_lesson(lesson_id, card_ids[])`, `remove_from_lesson(lesson_id, card_ids[])`
- `add_cards` und `add_conjugations` nehmen `lesson` (id oder Titel, ein unbekannter Titel legt sie an) und ordnen auch
  übersprungene Duplikate zu (`assigned_existing`). `search_cards` filtert mit `lesson` und zeigt pro Karte ihre Lektionen.

Server-Instructions wie im Prototyp (Lernender ist Deutsch-Muttersprachler auf A1, vorhandene Tags wiederverwenden,
für Verben lieber Lückentexte, kurze Sätze auf A1-Niveau).

**Auth:**
- `Authorization: Bearer <api_token>` auf `POST /mcp` (für Claude Code)
- `POST /mcp/t/<api_token>` als geheime URL (für claude.ai-Custom-Connectors ohne OAuth). Den Pfad im Logging filtern
  (`filter_parameters`, Request-Logging), damit das Token nicht in Logs landet.
- Später (eigener Meilenstein): OAuth 2.1 mit Dynamic Client Registration (z.B. Doorkeeper), damit sich claude.ai
  sauber verbinden kann.

### PWA
Rails 8 bringt `app/views/pwa/manifest.json.erb` und `service-worker.js` mit. Manifest und Icons aus dem Prototyp übernehmen.
Der Service Worker cacht nur Assets und die App-Shell. HTML-Seiten und Reviews laufen immer gegen den Server.

### Schwierige Karten
- Ab 4 Lapses zeigt das Bearbeiten-Modal einen Hinweis: „Oft vergessen – Notiz ergänzen oder umformulieren?“.
  Keine automatische Pause.

### Konjugationskarten
- Eine dritte Art `conjugation`: ein Verb in einer Zeit mit allen sechs Formen, abgefragt als Tabelle mit einem
  Eingabefeld pro Person (yo, tú, él/ella, nosotros, vosotros, ellos/ellas). Ein Review-Item pro Karte, die schlechteste
  Form zählt wie bei Lückentexten. Enter springt zur nächsten Form.
- Format in `es`: `tener (presente): tengo, tienes, tiene, tenemos, tenéis, tienen`. `-` lässt eine Person aus (z.B.
  vosotros), `|` trennt Alternativen. `de` ist die Bedeutung des Infinitivs. Gleiches Verb in gleicher Zeit ist ein Duplikat.
- MCP-Tool `add_conjugations(conjugations: [{ verb, tense, forms[6], de, hint?, notes?, tags? }])`.

## Betrieb
- **Backups außerhalb des Servers:** der tägliche `sqlite3 .backup` wird zusätzlich verschlüsselt auf einen externen
  Speicher kopiert (restic auf Hetzner Storage Box oder S3). Aufbewahrung 7 Tage, 4 Wochen, 6 Monate. Restore in `docs/DEPLOY.md`.
- **Uptime-Check** von außen auf `/up` mit Mail an den Betreiber.

## Nicht-funktional
- Alle Controller-Actions über `Current.user` gescoped. Ein Test belegt, dass User A keine Karten von User B sieht
  oder ändern kann (Web und MCP).
- Rate-Limit (Rails 8 `rate_limit`) auf Login, Registrierung und MCP.
- Performance: Review-Antwort (Rating → nächste Karte) unter 100 ms lokal. Indizes auf `review_items.due` und
  `cards.user_id`.
- Seeds: ein Demo-User mit etwa 15 Karten (Vokabeln aus A1-Lektion 1–2, mehrere Lückentexte zu ser/estar und tener).

## Meilensteine

Jeden Meilenstein mit grünen Tests abschließen und committen. Danach kurz zusammenfassen, was fertig ist und was offen bleibt.

1. **Gerüst:** `rails new` (sqlite, importmap, propshaft, ohne Tailwind), Auth-Generator, Registrierung mit Gate,
   Layout und portiertes CSS, Kamal-Config-Skelett.
2. **Domäne:** Modelle, Validierungen, Kind-Erkennung, Duplikatlogik, Tag-Normalisierung, FSRS-Entscheidung und
   Scheduler-Wrapper mit Golden Tests.
3. **Üben:** Startseite, Frei-üben-Formular, StudySession, Review-Frame, Stimulus für Prüfung und Tastatur, Requeue,
   Ende-Screen. Request-Specs für einen kompletten Durchlauf mit Lückentext.
4. **Verwalten:** Liste und Suche, Bearbeiten-Modal (auch aus der Session), Schnell-Import mit Vorschau, JSON-Export und -Import.
5. **MCP:** API-Tokens, `/mcp` mit beiden Auth-Varianten, alle Tools, Request-Tests für jedes Tool und für die User-Isolation.
6. **PWA und Deployment:** Manifest, Icons, Service Worker, Kamal-Deploy mit SQLite-Volume, Backup-Hinweis
   (Litestream oder Cronjob mit `sqlite3 .backup`).
7. **Sprache:** Lautsprecher-Button, automatisches Vorlesen als Einstellung, Hörmodus.
8. **Betrieb und Konten:** Backups außerhalb des Servers, Uptime-Check, SMTP, Einladungen per Mail, Admin-Ansicht
   mit Sperren. Abschließen, bevor andere Nutzer eingeladen werden.
9. **Erinnerungen:** Push-Subscriptions, Einstellungen mit Rhythmus und Uhrzeit, wiederkehrender Job, Service Worker
   mit `push` und `notificationclick`.
10. **Konjugation und schwierige Karten:** Konjugationskarten (Web, Schnell-Import, MCP), Lapse-Hinweis,
    MCP-Tool `get_recent_mistakes`.
11. *(optional)* OAuth für MCP, Offline-Reviews.
12. **Lektionen:** Modell, Tab, Lektionsseite mit Status und Üben, Filter in Frei üben, Kartenliste und Schnell-Import,
    „Weiter mit …“ auf der Startseite, Export/Import.
13. **Lektionen per MCP:** `list_lessons`, `create_lesson`, `update_lesson`, `delete_lesson`, `add_to_lesson`,
    `remove_from_lesson`; `add_cards`/`add_conjugations` mit `lesson`, `search_cards` mit Lektionsfilter.
14. **Fortschritt:** Zustand nach jedem Review in `review_logs`, Seite „Fortschritt“ mit Gesamtstatus, Lektionen und einem
    ruhigen Wochenverlauf (Reviews und neu sichere Karten, 12 Wochen, ohne Vergleiche und Ziele).
15. **Teilen & Abonnieren:** Lektion per Link teilen, Vorschau, abonnieren als Kopie, die Änderungen der Quelle folgt,
    solange die Karte lokal nicht bearbeitet wurde.

## Definition of Done (pro Feature)
- Läuft auf einem 390 px breiten Viewport mit einer Hand bedienbar.
- Funktioniert mit der Tastatur (Enter, 1–4).
- Tests decken Happy Path und die User-Isolation ab.
- Keine Konsolenfehler.
