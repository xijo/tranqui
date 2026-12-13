# Tranqui

Spanish vocabulary trainer for German speakers. Rails 8, SQLite, Hotwire. Spec: `docs/SPEC.md`, decisions: `docs/DECISIONS.md`.
The Node prototype in `reference/prototype/` is the functional reference.

## Development

```bash
bin/setup          # installs gems, prepares the database, builds the CSS
bin/dev            # http://localhost:3000, rebuilds the CSS on change
REGISTRATION_OPEN=true bin/dev   # allow sign-up without invitation
```

## Tests

```bash
bin/rspec                # all specs
bin/rspec spec/system    # browser specs (headless Chrome)
bin/rubocop
```
