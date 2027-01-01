# Decisions

## 1. FSRS: fsrs-rs via `nagori-fsrs`, scheduling policy in `app/models/scheduler/`

The memory model (stability, difficulty, interval per rating) comes from fsrs-rs, the FSRS reference implementation that Anki uses, through the `nagori-fsrs` bindings (FSRS-6, default weights, retention 0.9).
fsrs-rs leaves scheduling policy to the caller. `Scheduler::Review` adds it, following ts-fsrs 5.x as used by the prototype:

- Learning steps 1m/10m, relearning 10m; Hard in learning waits the mean of the first two steps (6 min).
- Intervals rounded to whole days, 1 to 36500; Hard ≤ Good < Easy.
- Fuzz with the ts-fsrs ranges, using Ruby's `Random` seeded per review, so the preview equals the stored result.
- Intervals are calendar days in `Time.zone`, so the time of day stays the same across DST.

Checked before adoption: nagori matches ts-fsrs 5.4.2 for stability and difficulty to f32 precision (worst relative error 4e-6 over 3,296 review steps × 4 ratings).
`test/models/scheduler_test.rb` replays golden sequences from ts-fsrs with fuzz off. Regenerate with `test/fixtures/files/fsrs/generate.mjs`.

Rejected:
- `fsrs_ruby` 1.0.0 (port of ts-fsrs): schedules Easy on the same day as Good, unclear maintenance.
- `fsrs` (rb-fsrs) 0.9.2: implements FSRS-4.
- Own port of ts-fsrs: correct, but the FSRS math is then ours to maintain.

Risk: `nagori-fsrs` is a 0.1 native gem with one maintainer. The app only uses `Scheduler.next` and `Scheduler.preview`, so a replacement stays local to `app/models/scheduler/`.

## 2. Registration and approval

Anyone can sign up. The account waits for approval (`users.approved_at` is empty): it sees only a waiting page and
sign-out, and API tokens and push do not work for it. Admins get a push notice and approve or reject (delete) it in
Einstellungen → Verwaltung.

An invitation link approves the account at once. Invitations are valid for 14 days and for one account, and redeeming
one is a single conditional update, so two sign-ups with the same link cannot both succeed.

The first account becomes admin only when it signs up approved, i.e. with an invitation from the console
(`bin/rails invitations:create`). Without that, a stranger could claim a new server by signing up first.

## 3. Time zone

`config.time_zone = "Europe/Berlin"`. "Heute geübt" counts reviews since local midnight in that zone, as the prototype does with the server's local time.

## 4. UI: Tailwind 4 with daisyUI 5, OpenMoji icons

This replaces the prototype CSS. The prototype look was never a deliberate choice.
`tailwindcss-rails` runs the standalone Tailwind binary, so the app keeps its Node-free build.
daisyUI 5.8.3 is vendored as `app/assets/tailwind/daisyui.mjs` and `daisyui-theme.mjs` and loaded with `@plugin`.
The themes `tranqui` and `tranqui-dark` live in `app/assets/tailwind/application.css`. The dark theme follows `prefers-color-scheme`.
A user can override that with `users.color_scheme` (`system|light|dark`): the layout then sets `data-theme` on `<html>`,
which disables daisyUI's `:root:not([data-theme])` media query. The `color-scheme` Stimulus controller applies a change
right away, including the `theme-color` meta tags.

Icons are OpenMoji 17.0.0 color SVGs in `app/assets/images/openmoji/`, rendered by `icon(:name)`. Only used icons are vendored.
OpenMoji is CC BY-SA 4.0. The settings page carries the attribution.

## 5. Service layer: interactors

Multi-step operations live in `app/interactors/` and use the `interactor` gem (3.2): `ImportCards`, `RegisterUser`.
Each class documents its context inputs and outputs in a header comment and calls `context.fail!` on failure.
Domain rules stay in models: validations, kind detection, scheduling (`Scheduler`), duplicate lookup (`Card::DuplicateFinder`).

## 6. Tests: RSpec with FactoryBot

All tests are RSpec specs in `spec/`: model, interactor, helper and request specs. Test data comes from factories in `spec/factories/`.
The FSRS golden file moved to `spec/fixtures/files/fsrs/`.
There are no browser specs. Client-side behaviour (answer check, keyboard) is checked by hand.

## 7. MCP: controller, stateless transport, token in the secret URL

`McpController` builds an `MCP::Server` (gem `mcp` 1.14) per request with `server_context: { user: }` and answers through
`StreamableHTTPTransport` with `stateless: true` and `enable_json_response: true`. Tools live in `app/tools/` and query
only `server_context[:user]`.
The SDK's DNS rebinding check is off: it allows only loopback hosts, Rails host authorization covers the host, and the
endpoint uses tokens, never cookies.

API tokens look like `tq_<base58>`. The database stores only the SHA256 digest. `last_used_at` is written at most once a minute.

For `/mcp/t/<token>`, the middleware `McpTokenPathFilter` moves the token into the Rack env before `Rails::Rack::Logger` runs.
Rails logs `/mcp/t/[FILTERED]`. kamal-proxy and Thruster log request paths on their own, so both have request logging off (see section 8).

## 8. PWA and deployment

The service worker caches assets (digest URLs, cache first), the icons and `public/offline.html`. Page navigations always go
to the network, and the offline page shows only when that fails. Reviews and MCP are never cached.

`config/deploy.yml` reads `KAMAL_SERVER` and `APP_HOST` from the environment, so the repository names no server.
`config.hosts` allows only `APP_HOST` in production.

kamal-proxy cannot leave paths out of its request log. Its container runs with `log-driver: none`. Without proxy logs,
TLS problems need a temporary reboot with logging (docs/DEPLOY.md). Thruster runs with `LOG_REQUESTS=false`.

Backups: a cron job on the host with `sqlite3 .backup` of the volume's `production.sqlite3` (docs/DEPLOY.md).
It needs no extra service. Litestream is the upgrade if backups have to be continuous.


## 9. Speech: Web Speech API, listening on es_de items

Speech runs in the browser with `speechSynthesis` and the first `es-ES` voice, falling back to any `es-*` voice. It needs
no server and no audio files. Browsers without a Spanish voice show no speaker buttons, and a listening prompt shows its
text after 1.5 s.

The listening direction `listen` is a practice filter option and quizzes the `es_de` items by ear. Both share one
schedule, so a card is never asked twice in one session. When `es_de` and `listen` are both chosen, listening wins.

iOS speaks only after a tap in the page. The first listening card of a session can stay silent until "Nochmal hören".

## 10. Reminders: Web Push from a recurring job

Reminders use Web Push with the gem `web-push` and a VAPID key pair in the credentials. A device is a
`push_subscription`. The rhythm, time and time zone belong to the user and apply to all devices. The first device
turns the rhythm on (daily, 18:00), and the browser supplies the time zone.

`SendRemindersJob` runs every 15 minutes and asks `Reminder#due?`. It sends within two hours after the chosen time,
so a server that was down does not remind at night. A day with a review counts as practised.

The notification has an action "Erinnerungen ausschalten". The service worker posts the subscription's endpoint to
`/push_subscription/off`, which needs no session: the endpoint is a secret known only to the browser and the server.
iOS shows no notification actions, so there the switch is in Einstellungen.

## 11. Conjugation cards: a verb table in the es field

A conjugation card stores its table as text in `es`: `tener (presente): tengo, tienes, tiene, tenemos, tenéis, tienen`.
The schema stays as it is, and quick import, the edit modal, search, JSON backup and `update_card` handle tables with
no extra code. `Card::Conjugation` parses the text. A table needs exactly six forms, and `-` leaves a person out.

One card is one review item and is asked as a whole table, so FSRS schedules the verb and tense together.
`add_conjugations` takes structured forms, because Claude fills six fields more reliably than it writes the text format.

## 12. Admin and hardening

Einstellungen → Verwaltung lists all accounts and invitations, the one place that queries beyond `Current.user`.
Blocking sets `users.blocked_at` and deletes the user's sessions, API tokens, push subscriptions and open invitations.
Sign-in and the session cookie check `User.unblocked`, API tokens `User.active` (approved and unblocked). Cards and progress stay, so unblocking is enough to restore an account.

The content security policy allows only this host. Importmap and Turbo get a nonce that is stable per session.
The server posts reminders to subscription endpoints, so they must be HTTPS URLs of a known push service
(FCM, Mozilla, Apple, Windows). Quick import takes at most 1000 lines, a JSON import at most 10 MB.

## 13. Lessons next to tags

A lesson (`lessons`, `lesson_cards`) is a curated collection to practice and later to share, such as a book chapter.
Tags stay as loose labels. A card can be in several lessons, and its progress belongs to the card, so practicing either lesson moves the same card.
`Card#lesson_ids=` only accepts the user's own lessons, and `Lesson#add_cards` only the user's own cards.
`lesson_cards` keeps insertion order and has no position column until someone needs to reorder cards inside a lesson.

`LearningStatus` counts cards, not review items: *neu* when no direction was practiced, *sicher* when every direction is in
review with a stability of at least 21 days (the interval FSRS would wait three weeks for at retention 0.9), otherwise *im Lernen*.
Suspended cards don't count. The practice buttons keep counting review items, like the home page.

Progress bars are inline SVG, because the CSP allows no inline `style` attributes.
On phones the nav shows only icons, except for the active entry, so five entries fit into 390 px.
Skipped duplicates in an import still join the target lesson, so a chapter is complete even when a word is already known.

## 14. Lessons in MCP

Tools take a lesson by id; `add_cards`, `add_conjugations` and `search_cards` also take an exact title, because Claude
usually knows the chapter name rather than the id. Only the add tools create a missing title, so a typo in a search
gives an error instead of an empty lesson. Lookups go through the token owner's lessons, so another user's lesson id
answers "nicht gefunden", like a card id does.

## 15. Progress history

Each review log stores the item's state and stability after the review (`state_after`, `stability_after`). A direction
"became secure" in the review that left it secure (see #13) when the review before it didn't, so it counts once and again
only after a relapse. Older logs have no state and aren't reconstructed: replaying FSRS over them would only approximate
the past, for example after cards were edited or suspended. A review after such a log counts as unknown, not as
newly secure, and the page says since when this is recorded while that is inside the 12 weeks.

The chart counts directions, not cards, because a card's status depends on all its directions at the same moment, which
the logs don't capture. Weeks start on Monday in the user's time zone. The lesson rows reuse `LearningStatus`; the "secure"
thresholds for items and logs sit side by side there.

## 16. Sharing and subscribing to lessons

A shared lesson has a random `share_token` (`/l/:share_token`). `SharedLessonsController` is the one place besides the admin
pages that reads another user's data, and only through `Lesson.shared.find_by!(share_token:)`: title, description and cards
of a lesson its author chose to share. `SyncLesson` reads the same, for a lesson the subscriber follows. The preview names
no author and shows no subscriber count.

Subscribing copies cards instead of pointing at the author's: progress, pausing and tags stay per user, and a deleted or
unshared source leaves the subscriber with everything they had. Each copy remembers its `source_card_id`; it follows the
source until the subscriber edits es, de, hint, notes or directions (`edited_locally_at`, set by `Card` unless `SyncLesson`
does the change). A card the subscriber already had joins the lesson as it is, because it is their own. Copies get no tags.

`lesson_cards.source_card_id` says which source card a membership mirrors, so the sync removes only memberships it made and
leaves cards the subscriber added. It has no foreign key on purpose: a deleted source card leaves its id behind, and the next
sync removes the membership. Titles and descriptions are copied once, so renaming a subscription sticks.

When the subscriber takes a synced card out of the lesson, or deletes the card, a tombstone (`lesson_exclusions`: lesson,
source card) keeps the sync from bringing it back. All removals go through `LessonCard.remove!` (`Lesson#remove_cards`,
`Card#lesson_ids=`, destroying a card), because join rows are deleted without callbacks. Adding a copy to the lesson again
clears its tombstone, and "Wieder aufnehmen" on the lesson page clears all of them.

Sync runs hourly (`SyncLessonsJob`) and when the subscriber opens the lesson more than 10 minutes after the last sync.
Subscribed lessons can't be shared on, so a shared lesson is always its author's own.

Listing is a second opt-in on top of the link (`listed_at`): lessons shared before the list existed were shared for
whoever has the link, so none of them became discoverable by itself. The list at `/l` is for signed-in users only and
reads other users' lessons through `Lesson.listed`, the third exception to the `Current.user` rule. It shows no author
and no subscriber counts and is sorted by when the lesson was listed, not by popularity. Unsharing clears `listed_at`,
so sharing again starts as link-only.

## 17. Incident: a migration cascaded away progress (2026-12-31)

`AddSharingToLessons` added foreign keys to the existing `cards` and `lessons` tables. SQLite can't add a foreign key in
place, so Rails rebuilds the table (copy, drop, create, copy back) and switches foreign keys off for that. Inside the
migration's transaction `PRAGMA foreign_keys = OFF` does nothing, so dropping the old `cards` table ran `ON DELETE CASCADE`:
all review items, review logs, tag links and lesson memberships were deleted. Cards, tags and lessons survived with their ids.

Production was restored from the nightly backup of the same morning with `INSERT OR IGNORE` of the lost rows for cards that
still existed; reviews from that day were lost. The migration now has `disable_ddl_transaction!`, which lets the rebuild
really switch foreign keys off. Not only foreign keys cause a rebuild: `remove_column`, `change_column`, `change_column_null`,
`change_column_default`, `rename_column` and some `add_column`s do too. So `config/initializers/sqlite_rebuild_guard.rb`
refuses any rebuild while a transaction is open and foreign keys are on; a migration without `disable_ddl_transaction!`
fails before it touches data. `.kamal/hooks/pre-deploy` backs up the database before every deploy.

Since then, foreign keys are not the default. A new reference gets one only for a good reason, written down in the
migration; otherwise the models clean up with `dependent:`. The existing foreign keys stay for now, because removing them
would rebuild the same tables again.
