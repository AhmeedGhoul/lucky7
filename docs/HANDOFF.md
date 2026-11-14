# FinBardo handoff for the next Claude session

**Written:** 2026-11-13, updated 2026-11-14 (all work below is built and tested).
**For:** a new Claude Code session on the same repository (`C:\Users\ahmed\OneDrive\Bureau\FinBardo`).
**Read this whole file first.** Then read `CLAUDE.md`, `docs/decisions.md` and `docs/BACKLOG.md`. After that,
start at section 6, "Next steps".

---

## 1. What FinBardo is

FinBardo is a mobile finance app for **AIESEC in Bardo**, a Local Committee (LC) in Tunisia. The user is the
developer, and they are also the **VP Finance**, who is the client.

| Part | Technology | Folder |
|---|---|---|
| Backend | NestJS 12 + TypeScript, Prisma 6, PostgreSQL (modular monolith) | `backend/` |
| Mobile app | Flutter (Android first, iOS later), Riverpod 3, go_router, dio, `decimal`, fl_chart | `mobile/` |
| Documentation | The specification PDF (v5.0), decisions, backlog, onboarding | `docs/` |

**Sources of truth, from strongest to weakest:**
1. The VP's recorded decisions in `docs/decisions.md`: V1–V21, plus the assumptions A1–A35.
2. The specification, `docs/spec.pdf` (v5.0). The user also has it as `FinBardo_Mobile.pdf`.
3. The code.

When a new conflict appears, record it in `docs/decisions.md` as a new open question. Never guess silently.

### 1.1 Rules you must never break (from `CLAUDE.md`)

**Money**
- Money is always an exact decimal: Postgres `NUMERIC(14,3)`, Prisma `Decimal`, Dart `decimal`.
- It travels over the API as a decimal string, e.g. `"798.180"`. Never use float, double or a JS `number` for money.
- The currency is TND only.

**Ledger**
- Use double entry. Every Done financial event creates exactly **one balanced journal entry**, in one database
  transaction, through `LedgerService.postEntry`.
- Balances, the P&L and person balances are always computed from journal lines. They are never stored.
- These things never post:
  - drafts and pending reminders
  - To-Do items
  - budgets
  - exchange amounts due
  - National Committee payables (only NC *payments* post)
- A posted entry is immutable. A correction is a reversal entry with a reason (`LedgerService.reverseEntry`).
- Nothing is counted twice. Transfers, handovers and reimbursements have no P&L effect.

**Roles and audit**
- There are three roles (V15):
  - `VP_FINANCE`: everything.
  - `FINANCE_MANAGER`: their money actions wait for VP approval (V17).
  - `VIEWER`: read-only. `RolesGuard` refuses every write, and the app hides the write buttons.
- Every write is audited (actor, action, before and after) through `AuditService.record`.
- Permissions are enforced on the backend. The app only hides UI.

**Hidden features**
- Features hidden by VP decisions (V2–V4) are hidden only through `mobile/lib/core/config/features.dart`.
- Never delete their backend code or tests.

**Tests**
- Every feature ships with tests.
- Each row of the spec §18 acceptance table is a test in `backend/test/acceptance.e2e-spec.ts`.
- Every new screen or sheet goes into `mobile/test/responsive/responsive_matrix_test.dart`, and the
  "Covered today" list in `mobile/README.md` is updated in the same task.

**Git**
- **Never** run `git commit`, `git push` or `git rebase`, and never create pull requests. The user does all git work.
- When a step is done and the tests pass, give a suggested commit message in Conventional Commits format,
  with a short body, **and no `Co-Authored-By` or any other attribution line**. Add the list of changed files.
- Before suggesting a commit, scan `git diff`, `git diff --cached` and the untracked files for secrets.
- Code, comments and UI text are in English. Explain each step simply to the user.

**Privacy and security**
- The GIS (AIESEC EXPA) API token lives only in `backend/.env`. Never print it, copy it or write it anywhere.
  Its rotation is backlog item B9.
- Synced exchange participants are real people. Keep the database local. Use demo data only in tests,
  fixtures and screenshots.
- Never type passwords into the app or the browser for the user. Ask the user to sign in.

---

## 2. Toolchain and how to run things (Windows machine)

- **Flutter 3.47.9** is a git checkout in `D:\flutter` (tag `3.47.9`). It is pinned to match CI. Run `flutter`
  from `mobile/`.
- **Node 26**, managed with nvm.
- **Docker Desktop** must be running. If `docker ps` fails with `dockerDesktopLinuxEngine`, start it with
  `Start-Process "C:\Program Files\Docker\Docker\Docker Desktop.exe"` and wait about a minute.
- Docker compose profiles live in the root `docker-compose.yml`:
  - `app`: run-only, for testers.
  - `dev`: `finbardo-api-dev` with hot reload on port 3000, plus `finbardo-postgres`.
  - `test`: runs every backend check (lint, typecheck, unit, e2e) against a separate `finbardo_test` database:
    ```bash
    docker compose --env-file backend/.env --profile test run --rm backend-test
    ```
- **Known clash:** a native Windows PostgreSQL 15 service (`postgresql-x64-15`) listens on 0.0.0.0:5432, so
  native tools such as `npx prisma ...` from the host hit the **wrong** database. Docker is not affected. Run
  database commands inside Docker. The user has not decided yet between a configurable `POSTGRES_PORT` and
  stopping the service. Ask once if it matters.
- **App on the emulator:**
  ```bash
  flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:3000
  ```
  Run it from `mobile/`, with the `dev` profile up.
- **Mobile checks:**
  - `flutter analyze`: must report "No issues found".
  - `flutter test`
  - `dart format lib test`
  - Strings live in `lib/core/l10n/app_en.arb`. The localization code is generated by `flutter gen-l10n`, and
    `flutter analyze` and `flutter test` also regenerate it.
- **Backend quick checks on the host** (these need no database):
  ```bash
  cd backend && npx tsc --noEmit -p tsconfig.json && npx eslint src test
  ```
  Unit tests:
  ```bash
  node --experimental-vm-modules node_modules/jest/bin/jest.js src/<folder>
  ```
  Run the e2e tests in Docker only.

---

## 3. Architecture in two minutes

### Backend modules (`backend/src`)

**Auth and users**
- `auth`: JWT with refresh tokens.
- `RolesGuard`: VIEWER is read-only. `@ViewerCanWrite()` marks the few exceptions.
- `users`

**Approvals (V17)**
- `approvals` is a global module.
- `ApprovalsService.register(kind, handler)` registers a handler for a kind of request.
- `needsApproval(actor)` is true for a Finance Manager unless `actor.approvedById` is set.
- `approve()` replays the handler as the requester, with `approvedById` set.

**Money**
- `ledger`: `LedgerService` is the only writer of journal entries.
- `transactions`: the manual transaction book. Draft, Pending and Done; reverse.
- `treasury`:
  - Bank 1, Bank 2 and Petty Cash.
  - Transfers, deposits and withdrawals (V14), handovers and reimbursements.
  - `TreasuryGuard.assertNoOverdraw` refuses any negative balance.
  - The Activity list (`GET /treasury/movements`).
- `people`: people and person statements.

**Exchange (GIS sync)**
- `exchange`: participants synced from the GIS GraphQL API. Each one has an amount-due "collection", which
  never posts. Payments post.
- The month logic is in `list-filters.ts` (`inMonth`, Tunis time).
- The fee table follows V8.

**Reports and Home**
- `reports`: the P&L (`PnlService.report`).
- `semesters`
- `dashboard`: the Home summary.

**Built this session**
- `national-committee`: spec §8, V18.
- `todos`: spec §12, V19.
- `notifications`: spec §14.3, V20.
- `statistics`: V21.

**Other**: `attachments`, which stores receipts in S3/MinIO.

### Mobile (`mobile/lib`)

- `core/router`
  - `routes.dart`: all paths.
  - `app_router.dart`: a `StatefulShellRoute` with 5 tabs: Home, Transactions, Operations, Treasury, People.
    Profile, Users and Approvals are root routes.
  - **Bug pattern to avoid:** pushing a shell route from a root-navigator page crashes with duplicate page keys.
    Use `context.go` for cross-tab targets.
- `core/refresh/refresh_all.dart`: `refreshAll(ref)` reloads every provider after any action, on every tab
  switch, and when the app comes back to the foreground. **Add every new provider there.**
- `features/*`: each feature has `data/` (API plus Riverpod providers), `domain/` and `presentation/`.
  Built this session:
  - `features/national_committee`: `nc_api.dart`, `nc_screen.dart` (year table and month screen),
    `nc_payment_sheet.dart`.
  - `features/todos`: `todos_api.dart`, `todos_screen.dart` (the list and the add/edit sheet).
  - `features/notifications/notifications.dart`: the API, the bell button with its badge, and the list screen.
  - `features/statistics/statistics_screen.dart`: the API and the screen, with an fl_chart bar chart.
- Shared widgets live in `core/widgets`: `AppCard`, `SectionCard`, `InfoRow`, `NoticeBanner`, `SheetScaffold`,
  `MoneyText`, `MoneyInput`, `AppSegmented`, `AppButton`, `EmptyState`, `ErrorState`, `SkeletonList`,
  `TonalChip` and `StickyActionBar`.

---

## 4. Decisions so far (short version; the full text is in `docs/decisions.md`)

- **V1–V7:**
  - Payment method instead of payment source.
  - Reconcile, advances and Petty Cash in deposits are hidden.
  - Exchange payments are shown in Transactions as read-only rows.
  - Exchange data comes from GIS.
  - The dashboard shows real exchange figures.
- **V8:** default amounts due.

  | Product | Short | Mid | Long |
  |---|---|---|---|
  | oGV | 200 | 200 | 200 |
  | oGTa, oGTe | 230 | 250 | 280 |
  | iGTa, iGTe | 250 | 280 | 320 |
  | iGV | to be set by VP Finance | | |

- **V9:** a payment has an amount, a date, a method and an optional description.
- **V10:** contract holder.
- **V11:** Operations works by month, with GV / GT tabs.
- **V12:** Transactions statistics include exchange payments and show Pending apart.
- **V13:** a past month is loaded from GIS on demand.
- **V14:**
  - Transfers go between Bank 1 and Bank 2 only.
  - A deposit moves Petty Cash to a bank. A withdrawal moves a bank to Petty Cash.
  - Reimbursements can be partial.
  - The Activity log lists every operation.
- **V15:** three roles. Users are managed in Profile → Users.
- **V16:** the event scenario calculator and the cash-flow forecast are **dropped**. Their §18 rows stay as
  `it.todo`, marked "dropped by VP decision V16".
- **V17:** a Finance Manager's money actions wait for VP approval. This covers:
  - Done, reverse
  - treasury operations
  - exchange payments and the contract answer
  - National Committee payments and reversals (added this session)
- **V18 (new):** National Committee payments, shown in Operations.
- **V19 (new):** the To-Do list.
- **V20 (new):** in-app notifications.
- **V21 (new):** statistics.
- **A34 (new):** National Committee rates live in code, and every calculated month stores the rates it used.
- **A35 (new):** a To-Do item can name an optional person.
- **Q11 (new, open):** should National Committee payments also appear as rows in Transactions?
- **Q12 (new, open):** should reminders also arrive as phone push notifications (local scheduled or Firebase)?

---

## 5. State on 2026-11-14 (everything below is built and tested)

All checks are green: backend lint, typecheck, unit and e2e (Docker `test` profile); mobile `flutter analyze` and
`flutter test` (including the responsive matrix and the contrast test).

**Since `1763b07` (decisions V8–V24, see `docs/decisions.md`):**
- Roles and approvals (V15, V17), automatic refresh, users in Profile.
- DM payments (spec §8, V18; called "DM" in the app, V24), To-Do (V19), in-app notifications (V20), statistics (V21).
- Re-approved OGX participants (V22): amount due shows 0, never counted by the DM; "Reported to the DM?" stays a
  notification until Yes. Endpoint `PATCH /exchange/participants/:id/reapproval`; migration
  `20261113200000_exchange_reapproval`.
- **Lucky7** (V23): new name, the VP's badge as logo (local use only: replace it before any store release), the
  board-game theme in light and dark, board-tile cards and buttons, animations (all off with reduce motion), lists
  that stop at the end without stretching.
- **Phone notifications** (V24, answers Q12): `mobile/lib/core/push/phone_notifications.dart`. Local notifications
  plus a WorkManager check about every 15 minutes; alerts and warnings pop up once; tap opens the screen.
- **Export data** (V24): Profile → Export data. Backend `GET /exports/xlsx` (`backend/src/exports/`, exceljs, every
  export audited as `data.exported`); mobile `features/export/{domain,data,presentation}`, share sheet with the
  Excel file attached. Money becomes Excel numbers only inside the file (A36).
- **P&L**: tapping a section lists every account's lines (`GET /reports/pnl/sections/:section/entries`); a "Bank and
  cash" card shows the balances on the last day of the period (`cash` in `GET /reports/pnl`).
- Wording: no bracketed asides or jargon in the app; unused strings and widgets removed.

- **Semester budget and terms** (V25, spec §10): `backend/src/budget/` (Excel/PDF reader, budget vs actual and
  advice as pure functions, `GET/POST/PATCH /budgets…`), migration `20261114100000_semester_budget`; mobile
  `features/budget/` (Budget screen from Home, import preview, edit with history). Advice feeds notifications and
  Home. P&L and export have a "Term" period (1 February to 31 January).

## 6. Next steps

1. The user will resend the full specification: compare it section by section with the code and record the gaps.
2. Then the roadmap below (P&L with the semester budget B2 first).

## 7. The roadmap after that (agreed with the VP; order from `docs/BACKLOG.md`)

1. **P&L rework together with the semester budget (B2, spec §10).**
   - One budget per semester: a planned TND amount per budgetable account (`isBudgetable`), actuals from journal
     lines, variance and execution %. Highlight overspent expenses and revenue below plan.
   - Keep an edit history (old value, new value, editor, date). The budget never posts.
   - Make §18 row 30 a real test.
   - The user wants the P&L screen reworked together with this. **Ask them what they want changed in the P&L
     before building.**
2. **Budget advice and notifications** on Home: an expense account near or over plan, revenue below plan. Turn the
   `it.todo` in `rules.spec.ts` into a real rule.
3. **CSV export** (P&L, transactions, National Committee table, person statement). Ask which ones first.
4. **Phone push notifications (Q12):** ask the VP for local scheduled notifications versus Firebase.
5. **UI/UX pass and a theme (B7).**
   - The user will send pictures of a "Monopoly-like" style. It must be an **original board-game theme**: no
     Monopoly or Hasbro names, logos, art, colour scheme or layout (gap analysis R8).
   - Build it as a token set in `core/theme`. It must pass `contrast_test.dart`, and the matrix needs a theme axis.
6. **The user will resend the full spec ("K charge")** to compare what is still missing. Compare it section by
   section with the code and record the gaps.
7. **Other backlog items:**
   - B8: withdrawal reasons. V14 answered this as "none".
   - B9: rotate the GIS token before release.
   - B10–B13: dependency upgrades.
   - B14: iOS build.
   - B15: Flutter / `material_ui` migration.

**Still open, so ask the user when relevant:**
- Q5: cancelled or withdrawn applications after APD.
- Q11: NC payments in Transactions.
- Q12: push notifications.
- The port 5432 clash.
- Are people and receipts direct for a Finance Manager (V17 assumption)?
- A34: should National Committee rates be editable in the app?

---

## 8. How to work with this user

- They write quickly and informally, often in long voice-to-text messages. Restate what you understood in short
  bullets before big changes. Ask only when a decision is genuinely theirs.
- They want **everything working and tested**, and they want the app running on the emulator to look at.
- They expect each finished step to end with:
  - a plain-English explanation;
  - the test results;
  - a suggested commit message with no attribution, plus the file list.
- When your budget runs low, write or update this file (`docs/HANDOFF.md`) so the next session can continue.
