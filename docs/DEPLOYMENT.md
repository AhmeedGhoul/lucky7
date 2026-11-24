# Lucky7 online: deploy, update, back up and fix

How the Lucky7 backend runs on the internet, and how to keep it running. Written after the first
deployment on 2026-11-14. Every command below was tested on the maintainer's Mac.

> **Never paste secrets into chats, issues or commits.** Secret values live only in the places listed
> in section 2. This guide names the settings, never their values.

---

## 1. What runs where

| Part | Service | Address / name | Free-plan limits |
|---|---|---|---|
| Backend (NestJS, Docker) | **Render** web service `lucky7-api` | `https://lucky7-br5o.onrender.com` | Sleeps after 15 min without requests; first request then takes ~50 s. 750 instance hours / month. |
| Database (PostgreSQL 18) | **Neon** project `my-first-project` (`cold-dew-96352981`), branch `production`, Frankfurt | connection string in `.env.local` / Render | 0.5 GB storage. Project does not expire. **6-hour** restore window. |
| Receipt photos | **Neon Object Storage**, private bucket `finbardo-attachments` (same branch) | S3 endpoint in Render settings | See the Neon console for current limits. |
| Source code | **GitHub** `AhmeedGhoul/lucky7`, branch `main` | git remote `mine` | Render redeploys on every push to `main`. |
| iPhone app | Profile/release build with `API_BASE_URL=https://lucky7-br5o.onrender.com` | home-screen name **Lucky7** | Free Apple ID: the app must be re-signed every 7 days (see section 9). |

The original project stays on git remote `origin` (`jemi3i/finbardo`). The local Mac setup (Homebrew
PostgreSQL 16, `backend/.env`, `http://<Mac IP>:3000`) is separate and unaffected by anything here.

Render only **runs** the code. It holds **no data**: all data is in Neon.

---

## 2. Where the settings and secrets are

| File / place | What | In git? |
|---|---|---|
| `backend/.env.render` (Mac) | All production settings for Render, including generated secrets | **No** (ignored by `.env.*`) |
| Render → `lucky7-api` → **Environment** | The same settings, used by the running server | — |
| `.env.local` (repo root, Mac) | Neon connection strings, written by `neon link` | **No** |
| `.neon` (repo root, Mac) | Neon org / project / branch IDs (no secrets) | **No** |
| `backend/.env` (Mac) | Local development settings (local database). **Never use on Render.** | **No** |
| `~/.config/neon/credentials.json` | Neon CLI login | outside the repo |

Settings Render needs (values in `backend/.env.render`):
`NODE_ENV=production`, `HOST`, `PORT`, `DATABASE_URL` (Neon, **must contain `neon.tech`**),
`JWT_ACCESS_SECRET`, `JWT_ACCESS_TTL`, `REFRESH_TOKEN_TTL_DAYS`, `THROTTLE_LIMIT`, `REFRESH_LIMIT`,
`TRUST_PROXY=1`, `S3_ENDPOINT`, `S3_REGION`, `S3_ACCESS_KEY`, `S3_SECRET_KEY`, `S3_BUCKET`,
`S3_FORCE_PATH_STYLE=true`, `S3_SIGNED_URL_TTL`, `EXPA_API_URL`, `EXPA_API_TOKEN`, `EXPA_LC_ID`,
`EXCHANGE_SYNC_ENABLED`, `TREASURY_PETTY_CASH_DEPOSITS_ENABLED`, `FIRST_VP_EMAIL`, `FIRST_VP_NAME`,
`FIRST_VP_PASSWORD`, `SEED_DEMO=false`.

Copy them to the clipboard without showing them (then Render → Environment → **Add from .env** → Cmd+V):

```bash
grep -v '^#' backend/.env.render | sed -E 's/^([A-Z0-9_]+)="(.*)"$/\1=\2/' | grep -vE '^[A-Z0-9_]+=$' | pbcopy
```

The last filter drops empty settings (`CORS_ORIGINS`, `S3_PUBLIC_ENDPOINT`): Render's import can refuse
them, and the backend does not need them.

---

## 3. What happens when the server starts

`backend/docker-entrypoint.sh` runs on every start (deploy, restart, wake-up after sleep):

1. `prisma migrate deploy`: applies **new** migrations only. It never deletes tables or data.
2. `prisma db seed`: makes sure the Chart of Accounts exists (safe to repeat).
3. **First VP account: only when the users table is empty.** With any user present it prints
   `First VP account not created: N user(s) already exist` and changes nothing.
   So changing `FIRST_VP_PASSWORD` on Render does **not** change any password.
4. Starts the API on port 3000. Render checks `GET /health`.

---

## 4. Update the backend (normal workflow)

1. Change the code and run the tests (`cd backend && npm test`).
2. Commit, then push to your repository's `main`:
   ```bash
   git push mine HEAD:main
   ```
3. Render builds and deploys automatically (2–10 minutes). Watch **Render → lucky7-api → Events / Logs**.
4. Check it:
   ```bash
   curl https://lucky7-br5o.onrender.com/health
   ```
   Expected: `{"status":"ok","database":"up",...}`.

New database migrations are applied automatically at start-up (section 3).

**Bring in updates from the original project** (`jemi3i/finbardo`):
```bash
git pull origin main
```
```bash
git push mine HEAD:main
```

**Roll back a bad deploy:** Render → lucky7-api → **Events** → an earlier successful deploy → **Rollback**.
A rollback does not undo database migrations; new migrations only add, so older code keeps working in
almost all cases.

---

## 5. Change a setting

Render → lucky7-api → **Environment** → **Edit** → change the value → **Save, rebuild, and deploy**.
Keep `backend/.env.render` in sync on the Mac so the next full paste is correct.

| You change | Effect |
|---|---|
| `JWT_ACCESS_SECRET` | Everyone's access token stops working; the apps refresh or ask to log in again. Min 32 chars, no `change-me`. |
| `EXCHANGE_SYNC_ENABLED` / `EXPA_API_TOKEN` | Turns the hourly GIS sync on/off (it only runs while the server is awake). |
| `FIRST_VP_*` | Nothing, unless the database has no users (section 3). Password min 12 characters. |
| `DATABASE_URL` | Points the server to another database. Only ever a Neon address. |

---

## 6. Is the database safe?

**These do NOT touch the data:** changing Render settings, redeploying, restarting, rolling back,
the server sleeping, deleting and recreating the Render service, pushing code, new migrations.

**These DO delete data. Never run them against Neon unless you mean it:**
- `npx prisma migrate reset` or `npx prisma db push --force-reset` with the Neon `DATABASE_URL`
  (Prisma also refuses AI-run resets without explicit consent).
- `DROP SCHEMA`, `DROP TABLE`, `TRUNCATE` in psql or the Neon SQL editor.
- Deleting the branch `production` or the project in the Neon console.

**Safety nets:**
1. Neon keeps a **6-hour history**: a mistake noticed within 6 hours can be undone with
   Neon console → Branches → `production` → **Restore** (to a time before the mistake).
2. **Your own backups** (section 7): make one every week and before any risky change. They are kept
   in `~/Documents/lucky7-backups`, outside the repo, so they are never committed.

Free Neon projects do not expire. Render's own free PostgreSQL (deleted after 30 days) is **not**
used, on purpose.

---

## 7. Back up (export) and restore

Needs the PostgreSQL 18 tools (Neon runs PostgreSQL 18; version 16 tools cannot dump it):
```bash
brew install postgresql@18
```

**Back up** (from the repo root; reads the Neon address from `.env.local`):
```bash
set -a; . ./.env.local; set +a; mkdir -p ~/Documents/lucky7-backups && /opt/homebrew/opt/postgresql@18/bin/pg_dump "$DATABASE_URL_UNPOOLED" --format=custom --no-owner --no-privileges --file="$HOME/Documents/lucky7-backups/lucky7-$(date +%Y-%m-%d_%H%M).dump"
```

**Check a backup** without restoring it (prints the number of tables with data, 28 today):
```bash
/opt/homebrew/opt/postgresql@18/bin/pg_restore --list ~/Documents/lucky7-backups/<file>.dump | grep -c "TABLE DATA"
```

**Test a restore locally** (temporary database, deleted afterwards; the online data is not touched):
```bash
/opt/homebrew/opt/postgresql@16/bin/createdb lucky7_restore_test && /opt/homebrew/opt/postgresql@18/bin/pg_restore --no-owner --no-privileges --dbname=lucky7_restore_test ~/Documents/lucky7-backups/<file>.dump; /opt/homebrew/opt/postgresql@16/bin/psql -d lucky7_restore_test -c "select email, role from users"; /opt/homebrew/opt/postgresql@16/bin/dropdb lucky7_restore_test
```
One "ignored error" about `transaction_timeout` is expected when the local server is PostgreSQL 16.

**Restore a backup INTO NEON** (replaces the online data; make a fresh backup first):
1. Neon console → Branches → **Create branch** from `production` (a safety copy).
2. Empty the online schema, then restore:
   ```bash
   set -a; . ./.env.local; set +a; /opt/homebrew/opt/postgresql@18/bin/psql "$DATABASE_URL_UNPOOLED" -c "DROP SCHEMA public CASCADE; CREATE SCHEMA public;" && /opt/homebrew/opt/postgresql@18/bin/pg_restore --no-owner --no-privileges --dbname="$DATABASE_URL_UNPOOLED" ~/Documents/lucky7-backups/<file>.dump
   ```
3. Render → lucky7-api → **Manual Deploy → Restart service**, then check `/health` and log in.

**Export for Excel instead:** the app's own **Profile → Export** screen produces the finance data as
Excel files; use it for reporting. The `.dump` file is for disaster recovery.

---

## 8. Start the database from zero (deliberately)

Only for a real fresh start (all transactions, users and history are lost):
1. Make a backup (section 7).
2. Make sure `FIRST_VP_EMAIL` / `FIRST_VP_NAME` / `FIRST_VP_PASSWORD` on Render are what you want
   (password **at least 12 characters**, otherwise the server refuses to start).
3. Empty the schema:
   ```bash
   set -a; . ./.env.local; set +a; /opt/homebrew/opt/postgresql@18/bin/psql "$DATABASE_URL_UNPOOLED" -c "DROP SCHEMA public CASCADE; CREATE SCHEMA public;"
   ```
4. Render → **Manual Deploy → Restart service**. Start-up recreates every table, the Chart of Accounts
   and the first VP account from the `FIRST_VP_*` settings.

---

## 9. Rebuild the iPhone app for the online server

From `mobile/`, with the phone paired to the Mac:
```bash
flutter build ios --profile --dart-define=API_BASE_URL=https://lucky7-br5o.onrender.com
```
```bash
xcrun devicectl device install app --device <iPhone UDID> build/ios/iphoneos/Runner.app
```
`xcrun devicectl list devices` shows the UDID. With a free Apple ID an install from Xcode expires after
7 days, so for daily use install through SideStore instead (below).

If the server address ever changes, rebuild with the new `API_BASE_URL`: the address is built into
release/profile apps.

### Build `Lucky7.ipa` (for SideStore)

From `mobile/` (writes `~/Desktop/Lucky7.ipa`, outside the repo):
```bash
flutter build ios --release --dart-define=API_BASE_URL=https://lucky7-br5o.onrender.com
```
```bash
W=$(mktemp -d) && mkdir -p "$W/Payload" && cp -R build/ios/iphoneos/Runner.app "$W/Payload/" && (cd "$W" && zip -qr -y Lucky7.ipa Payload) && mv "$W/Lucky7.ipa" ~/Desktop/Lucky7.ipa && rm -rf "$W"
```

### SideStore: re-sign automatically every 7 days, without the Mac

SideStore signs apps with your free Apple ID **on the iPhone** and refreshes them in the background.
The Mac is needed only for the first setup (and again if the iPhone is reset or a major iOS update
invalidates the pairing file).

One-time setup:
1. iPhone: install **LocalDevVPN** (App Store), open it, **Connect**, allow the VPN with your passcode.
2. Mac: download **iloader** only from `iloader.app` or `github.com/nab138/iloader` (releases), open the
   `.dmg`, drag iloader to Applications, open it.
3. Connect the iPhone with the cable, unlock it, **Trust** the Mac.
4. In iloader: sign in with your Apple ID, then **Install SideStore**. iloader also places the pairing file.
5. iPhone: Settings → General → VPN & Device Management → trust your Apple ID's developer profile.
6. Open SideStore (LocalDevVPN connected) and sign in with the same Apple ID if asked.

Install Lucky7:
1. AirDrop `~/Desktop/Lucky7.ipa` to the iPhone → **Save to Files**.
2. Delete the old Lucky7 that came from Xcode (SideStore installs its own copy; you log in once again).
3. SideStore → **My Apps** → **+** → pick `Lucky7.ipa`.

Keep it alive:
- Keep **LocalDevVPN connected** (Wi-Fi needed). SideStore refreshes in the background; open SideStore
  and tap the days counter → **Refresh All** if it ever gets close to 0.
- Free Apple ID: at most **3 sideloaded apps** active (SideStore counts as one).
- To update Lucky7: build a new `Lucky7.ipa`, AirDrop it, SideStore → My Apps → **+** → pick it.

---

## 10. Accounts

- `ahmed.ghoul@aiesec.net`: the first VP Finance account, created at the first deployment. Kept as the
  **emergency account**. Its password is `FIRST_VP_PASSWORD` in `backend/.env.render`.
- Day-to-day users are created in the app (Profile → Users, VP Finance only).
- There is no "forgot password" or change-password feature yet. If every VP password is lost, restore
  access with a new script or start from zero (section 8).

---

## 11. Troubleshooting

| Symptom (Render log or app) | Cause | Fix |
|---|---|---|
| `P1001: Can't reach database server at localhost:5432` | Render has the **local** `DATABASE_URL` | Paste the settings from `backend/.env.render` (section 2), not `backend/.env`. |
| `P1012: Environment variable not found: DATABASE_URL` | Settings not saved on Render | Environment → Add from .env → **Save, rebuild, and deploy**; check `DATABASE_URL` contains `neon.tech`. |
| `JWT_ACCESS_SECRET is the .env.example placeholder` | Example values pasted | Same as above. |
| Box `FinBardo could not start: Creating the first VP account…` | Empty database and a `FIRST_VP_PASSWORD` under 12 characters or the example value | Fix the value, redeploy. |
| `Not Found` (plain text) at the address | Wrong address | Use the address shown at the top of the Render service page. |
| App: "Waking up the server…" at start | Free server was asleep (V28) | Normal: wait up to a minute, the app continues by itself. |
| App: "Can't reach the server" | No internet, or the server is down | Check the internet, **Try again**; check `/health` and Render's logs. |
| App: connection error / timeout later, after the app stayed open but unused | Server went back to sleep while the app was open | Wait ~50 s and try again, or close and reopen the app. |
| App: "Invalid email or password" | Password typed wrong (case, `1` vs `l`, `0` vs `O`, iPhone auto-capital) | Paste it instead of typing. |
| Receipt upload fails | Wrong or missing `S3_*` settings | Compare with `backend/.env.render`; the bucket is `finbardo-attachments`. |
| `/health` says `"database":"down"` | Neon unreachable or address wrong | Check the Neon console (project status) and `DATABASE_URL`. |

## 12. Google Cloud Run (test, from v1.2.1)

Since v1.2.1 the apps talk to a second copy of the same backend on **Google Cloud Run**, in Belgium
(`europe-west1`), next to the Neon database. It wakes in about 9 s instead of about 50 s on Render. Render keeps
running during the test: both use the **same Neon database**.

| | |
|---|---|
| Project | `lucky7-514812` |
| Service | `lucky7-api`, region `europe-west1` |
| Address the apps use | `https://lucky7-api-745642031370.europe-west1.run.app` |
| Image | `Dockerfile.cloudrun` (production libraries only, compile cache, no start-up tasks) |
| Settings | plain ones on the service; secrets in **Secret Manager** (`lucky7-database-url`, `lucky7-jwt-access-secret`, `lucky7-s3-access-key`, `lucky7-s3-secret-key`, `lucky7-expa-api-token`, `lucky7-first-vp-password`) |
| Size | 1 CPU, 512 MB, 0–2 instances (sleeps when unused), startup CPU boost |
| GIS sync | **on** here (Render is suspended). While Cloud Run sleeps the hourly sync does not run; "Load month", "Sync now" and opening the Accepted page always work |
| Cost guard | budget alert at $5 in Billing → Budgets & alerts |

**Render is suspended** (since 2026-11-17): Cloud Run is the only server. Resume it on Render only to go back.

**Migrations:** the Cloud Run service never migrates (it must wake fast). A one-off job, **`lucky7-migrate`**, runs
`docker-entrypoint.sh tasks` with the normal image: migrations, the reference data (seed) and the first-account check,
then it stops. Run it on every update, **before** deploying the service, so the code never runs ahead of the database.

**Update Cloud Run** (from `backend/`, after `gcloud auth login`), in this order:
```bash
gcloud builds submit --project lucky7-514812 --region europe-west1 --config cloudbuild.migrate.yaml .
```
```bash
gcloud run jobs update lucky7-migrate --project lucky7-514812 --region europe-west1 --image europe-west1-docker.pkg.dev/lucky7-514812/cloud-run-source-deploy/lucky7-api:full --quiet
```
```bash
gcloud run jobs execute lucky7-migrate --project lucky7-514812 --region europe-west1 --wait
```
```bash
gcloud builds submit --project lucky7-514812 --region europe-west1 --config cloudbuild.cloudrun.yaml .
```
```bash
gcloud run deploy lucky7-api --project lucky7-514812 --region europe-west1 --image europe-west1-docker.pkg.dev/lucky7-514812/cloud-run-source-deploy/lucky7-api:fast --quiet
```
Without a new migration the first three steps can be skipped (running them anyway is harmless).
The service keeps its settings and secrets between deploys. To change a secret:
```bash
printf '%s' 'NEW VALUE' | gcloud secrets versions add lucky7-database-url --data-file=- --project lucky7-514812
```
then redeploy (the service reads `latest`). Files never uploaded to Google are listed in `backend/.gcloudignore`
(no `.env` file ever leaves the Mac).

**Switching back to Render:** rebuild the apps with `API_BASE_URL=https://lucky7-br5o.onrender.com`.

## 13. Website

**Main address: Cloudflare** (`https://lucky7-web.lucky7-web.workers.dev`, Worker `lucky7-web` serving the
static build, config in `web/wrangler.jsonc`). Update it from `web/` (after `npx wrangler login` once):

```bash
npm run build && npx wrangler deploy
```

The Cloud Run copy below (`lucky7-web` on Cloud Run) still works and can be deleted once nobody uses it.

### Cloud Run copy

The website in `web/` is a static React build served by nginx. It talks to the same API (`lucky7-api`).

**Update it** (from `web/`, after `gcloud auth login`):

```bash
gcloud run deploy lucky7-web --source . --project lucky7-514812 --region europe-west1 --allow-unauthenticated --port 8080 --memory 256Mi --max-instances 2 --quiet
```

The API address is built in from `web/.env.production` (`VITE_API_BASE_URL`, not a secret). The API must list the
website in `CORS_ORIGINS` (already set):

```bash
gcloud run services update lucky7-api --project lucky7-514812 --region europe-west1 --update-env-vars '^@^CORS_ORIGINS=https://lucky7-web.lucky7-web.workers.dev,https://lucky7-web-745642031370.europe-west1.run.app,https://lucky7-web-zduhiswasq-ew.a.run.app'
```

**Run it on a computer:** `cd web && npm install && npm run dev` (uses `web/.env.development`, the API on
`http://localhost:3100`; start the API with `CORS_ORIGINS=http://localhost:5173`). Tests: `npm test`.

