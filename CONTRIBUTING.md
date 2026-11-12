# Running and contributing to FinBardo

> **New developer?** Read [`docs/ONBOARDING.md`](docs/ONBOARDING.md) first: rules, architecture, flows,
> branches and pull requests.

There are two ways to use this repository:

1. **[Just run it](#1-just-run-it-windows)**: start FinBardo on your own computer and try it on your
   phone. You don't need any programming tools, only Docker Desktop.
2. **[Developer setup](#5-developer-setup)**: for changing the code.

---

## 1. Just run it (Windows)

> **⚠️ Read this first. This is a TEST setup.**
>
> - It runs on **your own computer**. It is **not for real accounting yet**: don't enter the LC's real
>   money records here as the official books.
> - There is **no backup**. If the computer breaks or Docker is reinstalled, the data is gone.
> - The **"wipe all"** command below **deletes all data permanently**. It cannot be undone.
> - Real use comes later, on a proper server with HTTPS and backups.

### Step 1: install Docker Desktop (once)

1. Go to <https://www.docker.com/products/docker-desktop/> and download **Docker Desktop for Windows**.
2. Run the installer. If it asks about **WSL 2**, keep it ticked.
3. Restart the computer when asked.
4. Open **Docker Desktop** from the Start menu and wait until it says **"Engine running"**
   (bottom-left). You can skip the sign-in.

Docker Desktop must be open every time you use FinBardo.

### Step 2: download FinBardo

1. On the GitHub page of the project, click the green **Code** button, then **Download ZIP**
   (or use the ZIP file the maintainer sent you).
2. Right-click the ZIP, choose **Extract All…**, and extract it to an easy place, for example
   `C:\FinBardo`.

### Step 3: open a terminal in the FinBardo folder

1. Open the extracted folder in File Explorer. It is the one that contains `docker-compose.yml`,
   `backend` and `mobile`.
2. Click in the address bar at the top, type `powershell`, and press **Enter**.
   A blue or black window opens, already in the right folder.

Type (or paste) every command below into this window and press **Enter**.

### Step 4: create your settings file (once)

1. Copy the example settings:
   ```
   copy backend\.env.example backend\.env
   ```
2. Open the copy in Notepad:
   ```
   notepad backend\.env
   ```
3. At the bottom, fill in **your own account** (this becomes the first VP Finance login):
   ```
   FIRST_VP_EMAIL=your.email@example.org
   FIRST_VP_NAME="Your Full Name"
   FIRST_VP_PASSWORD=choose-a-password-of-12-or-more-characters
   ```
   The example password `CHANGE-ME-at-least-12-chars` is refused on purpose.
   The account is created **only the first time**, when there are no users yet. Changing these
   lines later does nothing to an existing account.
4. Optional, to explore with ready-made demo data: change `SEED_DEMO=false` to `SEED_DEMO=true`.
   This adds two demo accounts and example transactions (see [Logins](#logins)).
5. Optional, to see receipt photos on the phone: set `S3_PUBLIC_ENDPOINT` to your computer's address
   with port **9000**, e.g. `S3_PUBLIC_ENDPOINT=http://192.168.1.20:9000`
   ([how to find the address](#find-your-computers-address)).
6. Save (**Ctrl+S**) and close Notepad.

### Step 5: start FinBardo

Run this **one command**:

```
docker compose --env-file backend/.env --profile app up -d --build
```

The first time it downloads and builds everything, which takes a few minutes. Later starts are
much faster.

### Step 6: check that it works

Open this address in your browser: <http://localhost:3000/health>

You should see a line containing `"status":"ok"`. If the page does not load, wait 30 seconds
and refresh. If it still fails, see [Something went wrong](#something-went-wrong).

### Logins

- **Your account**: the `FIRST_VP_EMAIL` and `FIRST_VP_PASSWORD` you wrote in Step 4.
- **Demo accounts** (only with `SEED_DEMO=true`), both with the password `demo-password-2026`:
  - `vp.demo@finbardo.local`: VP Finance
  - `fm.demo@finbardo.local`: Finance Manager

### Everyday commands

Run them in the FinBardo folder (Step 3).

| What                                         | Command                                                                 |
| -------------------------------------------- | ----------------------------------------------------------------------- |
| Start (same as Step 5)                       | `docker compose --env-file backend/.env --profile app up -d --build`    |
| Stop (data is kept)                          | `docker compose --env-file backend/.env --profile app down`             |
| See the server's messages                    | `docker compose --env-file backend/.env --profile app logs api`         |
| ⚠️ **Wipe all**: delete ALL data permanently | `docker compose --env-file backend/.env --profile app down -v`          |

After **wipe all**, the next start is like the very first one: your account from `backend\.env`
is created again, plus the demo data if `SEED_DEMO=true`.

**New version:** download and extract the new ZIP, copy your old `backend\.env` into the new
`backend` folder, and run the start command from the new folder. Your data is kept.

### Something went wrong

- **"docker is not recognized"** or **"cannot connect to the Docker daemon"**: open Docker Desktop
  and wait for "Engine running", then try again.
- **"port is already allocated"**: another program uses port 3000, 5432 or 9000. Close it or
  restart the computer.
- **The health page doesn't load**: look at the server's messages (`logs api` in the table above).
  If you see a box starting with **"FinBardo could not start"**, it says what to fix. A common one
  is the password in `FIRST_VP_PASSWORD`. Fix `backend\.env` and run the start command again.
- Still stuck: send the output of the `logs api` command to the maintainer.

---

## 2. Use the app on your phone (same Wi-Fi)

The phone talks to FinBardo running on your computer, so both must be on the **same Wi-Fi**.

### Find your computer's address

1. In the terminal, run:
   ```
   ipconfig
   ```
2. Find the section for your Wi-Fi (**"Wireless LAN adapter Wi-Fi"**) and the line
   **IPv4 Address**, for example `192.168.1.20`. That is your computer's address.

The address can change when the computer reconnects to the Wi-Fi. If the app suddenly can't
connect, check `ipconfig` again.

### Let the phone through the Windows firewall (once)

Your Wi-Fi must be set as a **private** network: **Settings → Network & internet → Wi-Fi →**
(your network) **→ Network profile type: Private**.

Then allow FinBardo's ports **on private networks only**. Do this **one** way:

**Option A: one command.** Open PowerShell **as administrator** (Start menu → type `powershell`
→ right-click → **Run as administrator**) and run:

```
netsh advfirewall firewall add rule name="FinBardo test" dir=in action=allow protocol=TCP localport=3000,9000 profile=private
```

**Option B: with the mouse.**

1. Start menu → **Windows Defender Firewall with Advanced Security**.
2. Click **Inbound Rules** on the left, then **New Rule…** on the right.
3. Choose **Port** → Next.
4. Choose **TCP**, **Specific local ports**: `3000, 9000` → Next.
5. **Allow the connection** → Next.
6. Tick **only "Private"**. Untick **Domain** and **Public** → Next.
7. Name: `FinBardo test` → Finish.

Port 3000 is the app's server, port 9000 is the receipt photos. On a public Wi-Fi (café, hotel)
the rule does not apply, which is what we want.

### Point the app to your computer

1. Open FinBardo on the phone. On the login screen, under **Sign in**, tap **Change** (next to
   "Server: …").
2. Enter `http://<your address>:3000`, for example `http://192.168.1.20:3000`.
3. Tap **Test connection**. You should see **"Connected"**. If not, check the address, that the
   phone is on the same Wi-Fi, and the firewall rule.
4. Tap **Save**, then sign in.

The phone remembers the address. **Use the default** in the same screen removes it.

---

## 3. Install the app on an Android phone

The maintainer sends you a file named like `finbardo-test-2026-11-10.apk`.

### How it is sent

- **Recommended: Google Drive.** The maintainer shares a Drive link. Open it on the phone and
  tap **Download**.
- WhatsApp, Telegram or email can work, but some of them block or rename `.apk` files. If the file
  arrives as `.zip` or doesn't open, ask for the Drive link instead.

### Install it

1. On the phone, open the downloaded file (from the notification, the **Files** app → Downloads,
   or Chrome's downloads).
2. Android says that installing from this source is not allowed. Tap **Settings**, turn on
   **Allow from this source** for that app (Chrome, Files, Drive…), and go back.
3. Tap **Install**.
4. If **Google Play Protect** warns that the app is unknown, tap **More details → Install anyway**.
   It is unknown because it is a test build that isn't on the Play Store.
5. Open **FinBardo** and follow [Point the app to your computer](#point-the-app-to-your-computer).

**Updates:** install the new APK the same way. It replaces the old one and keeps the saved server
address. If Android refuses ("App not installed"), uninstall the old FinBardo first.

You can turn **Allow from this source** off again after installing.

---

## 4. For the maintainer: build and send the test APK

Requires Flutter and the Android SDK (see [Developer setup](#5-developer-setup)).

```bash
mobile/scripts/build-test-apk.sh                            # address chosen in the app
mobile/scripts/build-test-apk.sh http://192.168.1.20:3000   # optional default address
```

The APK lands in `mobile/dist/finbardo-test-<date>.apk` (git-ignored). It is large (about 230 MB),
which is normal for a debug build. That is another reason to send it through Google Drive.

- It is a **debug** build: the login screen shows the **Server address** setting, and plain HTTP
  is allowed. Release builds hide the setting, ignore any saved address and require
  `--dart-define=API_BASE_URL`. Never publish a debug APK.
- Send it through Google Drive (upload, then **Share → Anyone with the link**, or share with
  the client's Google account). Remove the share when it is no longer needed.
- Debug builds are signed with your local debug key. To update over an earlier install, build on
  the same machine. Otherwise the client must uninstall first.

---

## 5. Developer setup

For changing the code. Start with [`docs/ONBOARDING.md`](docs/ONBOARDING.md). See [`README.md`](README.md) for the full commands and
[`mobile/README.md`](mobile/README.md) for the app.

### Tools

- **Node.js 26** and npm
- **Docker** with Docker Compose
- **Flutter** (stable) and the Android SDK, for the mobile app
- Git. The repository uses LF line endings everywhere (`.gitattributes`), including on Windows.

### Backend in Docker with hot reload (recommended, "dev" profile)

Only Docker is needed. The source is bind-mounted, so saving a file under `backend/src` restarts the
API in a few seconds (file polling is on, so this also works on Windows/WSL).

```bash
cp backend/.env.example backend/.env                          # first time; fill FIRST_VP_* (and SEED_DEMO=true for demo data)
docker compose --env-file backend/.env --profile dev up -d --build
docker compose --env-file backend/.env logs -f api-dev        # wait for "Nest application successfully started"
```

On every start it applies migrations, seeds the Chart of Accounts, creates the first VP Finance
(only when there are no users) and, with `SEED_DEMO=true`, loads the demo data. The API is on
<http://localhost:3000> (`/health`). `node_modules` lives in a Docker volume and is reinstalled
automatically when `package-lock.json` changes. Stop with `docker compose --env-file backend/.env --profile dev down`
(add `-v` to wipe all data).

Run **all backend checks** (lint, type check, unit and e2e tests) in Docker:

```bash
docker compose --env-file backend/.env --profile test run --rm backend-test
```

The e2e tests use a separate database (`finbardo_test`, recreated on every run), a separate bucket
(`finbardo-test`) and always the fake GIS client (`backend/test/fake-gis.ts`): your dev data and the
real GIS API are never touched. This container doesn't read `backend/.env`, so no real token can reach it.

Only one API at a time: the `app` profile, the `dev` profile and `npm run start:dev` all use port 3000.

### GIS exchange sync (off by default)

`EXCHANGE_SYNC_ENABLED=false` in `backend/.env.example`, so nobody pulls real participant data by
accident. To try the real sync, put **your own** token in **your** `backend/.env` (gitignored, never
committed, never pasted into issues, logs or screenshots):

```
EXPA_API_TOKEN=<your token>
EXCHANGE_SYNC_ENABLED=true
```

Then restart the API. `npm run exchange:sync:dry` (in `backend/`) shows what a sync would change
without writing anything. Synced participants are real people: keep that database local.

### Backend natively (database and storage in Docker)

```bash
cp backend/.env.example backend/.env            # first time; adjust the values
docker compose --env-file backend/.env up -d    # PostgreSQL + S3 storage only (no "app" profile)
cd backend
npm install
npx prisma migrate dev
npx prisma db seed                              # Chart of Accounts
npm run user:create -- --email you@example.org --name "Your Name" --role VP_FINANCE
npm run seed:demo                               # optional demo data
npm run start:dev                               # http://localhost:3000
```

The `api` container (profile `app`) is only for the run-only setup. Don't start it while
`npm run start:dev` runs: both use port 3000.

### Mobile

Flutter runs natively (not in Docker). Setup on Windows and Linux, and how to point the app at the
dev backend (emulator, USB phone or Wi-Fi): see [`mobile/README.md`](mobile/README.md#setup-windows-and-linux).

### Before sending a change

- Backend: `npm test`, `npm run test:e2e`, `npm run lint:check`, `npm run typecheck`, `npm run format:check`
  (or everything at once in Docker, see above).
- Mobile: `flutter analyze` (zero issues) and `flutter test`. New screens and sheets follow the
  responsive rules in `mobile/README.md` and are added to `test/responsive/responsive_matrix_test.dart`.
- Read the project rules in [`CLAUDE.md`](CLAUDE.md): money is always exact decimals, every Done
  record posts one balanced journal entry, and every write is audited.
- Commit messages follow Conventional Commits. Never commit `.env` files, tokens or passwords.
