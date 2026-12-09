# CLAUDE.md

Rails-8-App: ein Spanisch-Vokabeltrainer für deutschsprachige Lernende. Die vollständige Spec steht in `docs/SPEC.md`,
der funktionierende Node-Prototyp als Referenz liegt in `reference/prototype/` (nur lesen, nicht weiterentwickeln).

## Arbeitsweise
- Vor dem ersten Code `docs/SPEC.md` und den Prototyp vollständig lesen.
- Nach den Meilensteinen der Spec arbeiten, einer nach dem anderen. Pro Meilenstein gibt es grüne Tests, einen Commit und eine kurze
  Zusammenfassung.
- Offene Entscheidungen (z.B. die Wahl der FSRS-Bibliothek) kurz begründen und in `docs/DECISIONS.md` festhalten.
- Wenn die Spec und der Prototyp sich widersprechen, gilt die Spec. Wenn die Spec schweigt, gilt das Verhalten des Prototyps.

## Konventionen
- Code und Kommentare auf Englisch, UI-Texte auf Deutsch (direkt in den Views, kein i18n nötig).
- The Rails Way: Hotwire, Stimulus, schlanke Controller, Logik in Models und POROs (`app/models/...`).
- Jede Query auf fachliche Daten läuft über `Current.user` (`Current.user.cards…`), niemals `Card.find(params[:id])`.
- Kein Node-Build, kein Tailwind. CSS liegt in `app/assets/stylesheets/` und basiert auf `reference/prototype/public/style.css`.
- Keine Streaks, Ziele, Badges oder Notifications einbauen, auch nicht „nur optional“ (siehe Produktprinzipien).

## Befehle
- `bin/dev` für den Dev-Server
- `bin/rails test` und `bin/rails test:system` für die Tests
- `bin/rubocop` für den Lint
- `bin/rails db:seed` legt den Demo-User an (Zugangsdaten stehen in `db/seeds.rb`)
