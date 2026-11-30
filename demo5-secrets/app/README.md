# Guestbook - demo 5 edition

The demo 1 guestbook (Flask + PostgreSQL), changed so that secret handling
shows on the page. Pushed to Gitea `ocpdemo/guestbook-secrets` by
`demo5-secrets/setup.yml`; demo 1's `ocpdemo/guestbook` is not touched.

- **Environment / banner:** `APP_ENV`, `APP_COLOR` (ConfigMap `guestbook-config` - not secret).
- **Database:** `DB_HOST`, `POSTGRESQL_DATABASE` (ConfigMap); the login is read
  from `/var/run/secrets/db/username` and `password` on every connection, so a
  rotated password needs no restart. Falls back to `POSTGRESQL_USER` /
  `POSTGRESQL_PASSWORD` env vars. The page shows `session_user` - the login
  actually used.
- **API key:** the same Secret key twice - env var `API_KEY` (fixed when the
  pod starts) and the file `/var/run/secrets/api/api-key` (read per request).
  Only the masked last 4 characters are shown.
- **TLS:** if `/var/run/secrets/tls/tls.crt` exists, its expiry and issuer.
- The page refreshes itself every 15 seconds, so rotations show without
  clicking.
- **Health:** `/healthz` (liveness), `/readyz` (readiness - checks the database).
