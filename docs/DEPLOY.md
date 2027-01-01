# Deployment

Kamal 2 deploys one container to one server. kamal-proxy in front terminates TLS with Let's Encrypt.
All SQLite databases live in the Docker volume `tranqui_storage`, mounted at `/rails/storage`.

## Requirements

- A server with Docker and SSH access as root, ports 80 and 443 open.
- A DNS record for the domain that points to the server.
- `config/master.key` locally. `.kamal/secrets` reads it.

`config/deploy.yml` reads server and domain from the environment:

```bash
export KAMAL_SERVER=203.0.113.10 APP_HOST=tranqui.example.org
```

## Server hardening

- SSH takes keys only: `/etc/ssh/sshd_config.d/00-keys-only.conf` sets `PasswordAuthentication no`.
- The `kamal` network has IPv6, so kamal-proxy sees the real address of IPv6 clients (rate limits, sessions).
  Without it, Docker forwards IPv6 through its userland proxy and every IPv6 client appears as `172.18.0.1`.
  On a new server, before `bin/kamal setup`: `docker network create --ipv6 kamal`.

## First deploy

1. `bin/kamal setup`
2. Create the first invitation: `bin/kamal app exec 'bin/rails invitations:create'`. It prints the link.
3. Open the link and sign up. The first account with this invitation becomes admin. Others can sign up and wait for your approval.
4. Invite others from Einstellungen → Verwaltung.

Later deploys: `bin/kamal deploy`. Migrations run on boot (`bin/docker-entrypoint`).

## Logs

- `bin/kamal logs` shows the Rails log. Requests to the secret MCP URL show as `/mcp/t/[FILTERED]`.
- Thruster request logging is off (`LOG_REQUESTS=false`).
- The kamal-proxy container keeps no logs (`log-driver: none`), because it logs full request paths.
  To debug TLS or routing, remove `proxy.run` from `config/deploy.yml`, run `bin/kamal proxy reboot`, and restore it afterwards.

## Backups

Only `production.sqlite3` holds user data. The cache, queue and cable databases can be lost.

A cron job on the server with `sqlite3 .backup` copies the database consistently while the app runs:

```cron
# /etc/cron.d/tranqui-backup
15 3 * * * root umask 077 && mkdir -p /var/backups/tranqui && sqlite3 /var/lib/docker/volumes/tranqui_storage/_data/production.sqlite3 ".backup '/var/backups/tranqui/production-$(date +\%F).sqlite3'" && find /var/backups/tranqui -name 'production-*.sqlite3' -mtime +14 -delete
```

This needs `sqlite3` on the host (`apt install sqlite3`). `umask 077` keeps the backups readable by root only. Copy `/var/backups/tranqui` off the server, for example with restic or rsync.
Litestream is an option for continuous replication to S3-compatible storage.

### Before every deploy

`.kamal/hooks/pre-deploy` runs before `bin/kamal deploy` and backs up the database on the server to
`/var/backups/tranqui/production-predeploy-<UTC time>.sqlite3`, so there is always a copy from right before the migrations.
It connects with `ssh root@<server>` and needs `sqlite3` on the host, like the cron job. If the backup fails, the deploy stops.
The cron job's cleanup removes these after 14 days as well.

To go back after a bad deploy: `bin/kamal app stop`, then on the server copy the backup over
`/var/lib/docker/volumes/tranqui_storage/_data/production.sqlite3` (remove `production.sqlite3-wal` and `-shm` next to it),
deploy the previous version and start the app. If only some tables were damaged, merge them back instead, as in
`docs/DECISIONS.md` #17, so nothing written since the deploy is lost.

Each user can also export their cards as JSON under Einstellungen → Daten sichern.

### Restore

```bash
bin/kamal app stop
scp production-2027-01-15.sqlite3 root@$KAMAL_SERVER:/var/lib/docker/volumes/tranqui_storage/_data/production.sqlite3
ssh root@$KAMAL_SERVER 'rm -f /var/lib/docker/volumes/tranqui_storage/_data/production.sqlite3-{wal,shm} && chown 1000:1000 /var/lib/docker/volumes/tranqui_storage/_data/production.sqlite3'
bin/kamal app boot
```

## Mail

Password reset mails need SMTP settings in `config/environments/production.rb` and the credentials. They are not configured yet.

## Reminders

The VAPID key pair for Web Push is in the credentials (`vapid.public_key`, `vapid.private_key`). A new key pair
invalidates every subscription, and users have to turn reminders on again.

Solid Queue runs in Puma (`SOLID_QUEUE_IN_PUMA`) and starts `SendRemindersJob` every 15 minutes (`config/recurring.yml`).
Send one reminder by hand:

```sh
bin/kamal app exec -i 'bin/rails runner "SendReminder.call(user: User.find_by!(email: ARGV[0]))" <email>'
```
