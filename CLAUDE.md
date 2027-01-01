# CLAUDE.md

Rails-8-App: ein Spanisch-Vokabeltrainer für deutschsprachige Lernende. Die vollständige Spec steht in `docs/SPEC.md`.
Der Node-Prototyp, nach dem die App gebaut wurde, ist nur noch in der Git-Historie (`git show 77cc177:reference/prototype/<datei>`).

## Arbeitsweise
- Vor dem ersten Code `docs/SPEC.md` vollständig lesen.
- Nach den Meilensteinen der Spec arbeiten, einer nach dem anderen. Pro Meilenstein gibt es grüne Tests, einen Commit und eine kurze
  Zusammenfassung.
- Offene Entscheidungen (z.B. die Wahl der FSRS-Bibliothek) kurz begründen und in `docs/DECISIONS.md` festhalten.
- Wenn die Spec schweigt, gilt das bestehende Verhalten der App.

## Konventionen
- Code und Kommentare auf Englisch, UI-Texte auf Deutsch (direkt in den Views, kein i18n nötig).
- The Rails Way: Hotwire, Stimulus, schlanke Controller. Domänenlogik in Models und POROs (`app/models/...`).
- Service-Layer: Abläufe über mehrere Models oder mit Seiteneffekten sind Interactors in `app/interactors/` (Gem `interactor`),
  benannt als Verb + Objekt (`ImportCards`, `RegisterUser`). Controller rufen sie mit `.call` auf und prüfen `success?`.
- Jede Query auf fachliche Daten läuft über `Current.user` (`Current.user.cards…`), niemals `Card.find(params[:id])`.
  Ausnahmen stehen in `docs/DECISIONS.md`: die Admin-Verwaltung und geteilte Lektionen (per Token, wenn geteilt, oder in der Liste, wenn gelistet).
- Kein Node-Build. CSS: Tailwind 4 über `tailwindcss-rails` (Standalone-Binary) mit daisyUI 5 als vendored Plugin,
  Theme in `app/assets/tailwind/application.css`. daisyUI-Komponenten zuerst, Utility-Klassen für Layout.
- Icons: OpenMoji über den Helper `icon(:name)`. Neue Icons als SVG nach `app/assets/images/openmoji/` und in `ApplicationHelper::ICONS`.
- Foreign Keys nur mit gutem Grund, nicht als Standard: `t.references … foreign_key: false` bzw. `add_reference` ohne
  `foreign_key`. Ein guter Grund ist z.B. eine Kaskade, die das Model nicht zuverlässig leisten kann. Der Grund steht als
  Kommentar in der Migration. Löschen und Aufräumen regeln sonst die Models (`dependent:`).
- Migrationen (SQLite): `add_foreign_key`, `remove_column`, `change_column`, `change_column_null`, `change_column_default`,
  `rename_column` und manche `add_column` bauen die Tabelle neu. Solche Migrationen brauchen `disable_ddl_transaction!`,
  sonst löscht `ON DELETE CASCADE` beim Neuaufbau alle abhängigen Zeilen (siehe `docs/DECISIONS.md` #17).
  `config/initializers/sqlite_rebuild_guard.rb` bricht eine solche Migration ohne `disable_ddl_transaction!` ab.
- Tests: RSpec mit FactoryBot, keine Fixtures. Nur Ruby-Specs: Model, Interactor, Request. Keine Browser- oder System-Specs.
- Keine Streaks, Ziele, Badges oder Zähler, die ein schlechtes Gewissen machen, auch nicht „nur optional“. Fortschritt
  zeigen ist erwünscht (wo stehe ich, wo mache ich weiter), aber ohne zu drängeln. Push-Nachrichten nur als Erinnerung,
  die der Nutzer selbst einschaltet (siehe Produktprinzipien und Erinnerungen in der Spec).

## Befehle
- `bin/dev` für den Dev-Server
- `bin/rspec` für die Specs
- `bin/rubocop` für den Lint
- `bin/rails db:seed` legt den Demo-User an (Zugangsdaten stehen in `db/seeds.rb`)
