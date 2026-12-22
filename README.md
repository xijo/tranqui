# Tranqui

Spanish vocabulary trainer for German speakers. Rails 8, SQLite, Hotwire. Spec: `docs/SPEC.md`, decisions: `docs/DECISIONS.md`.
The Node prototype in `reference/prototype/` is the functional reference.

## Development

```bash
bin/setup          # installs gems, prepares the database, builds the CSS
bin/dev            # http://localhost:3000, rebuilds the CSS on change
bin/rails invitations:create      # prints a sign-up link
```

## Tests

```bash
bin/rspec
bin/rubocop
```

## Deployment

Kamal 2 with SQLite in a Docker volume. Setup, logs and backups: `docs/DEPLOY.md`.
