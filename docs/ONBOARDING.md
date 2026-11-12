# FinBardo onboarding

Start here. This page is short on purpose: it explains the essentials and links to the detailed docs.

## 1. What FinBardo does and for whom

FinBardo is the mobile finance app of **AIESEC in Bardo**, a Local Committee (LC) in Tunisia. It
is used by the LC's finance team: the **VP Finance** and the **Finance Managers**. They record
income and expenses, move money between Bank 1, Bank 2 and Petty Cash, track money that members
paid personally or collected for the LC, and follow up on exchange participants' fees. In return
they get a live P&L, treasury balances and per-person balances, computed from a double-entry ledger.

Exchange participants (OGX people approved to go abroad, ICX people hosted by Bardo) are imported
from the AIESEC GIS API. The team then records each participant's payments.

**Source of truth.** The VP Finance is the client. His decisions (V1–V7 and later ones, in
[`docs/decisions.md`](decisions.md)) override the functional spec [`docs/spec.pdf`](spec.pdf) (v5.0)
where they conflict. The spec applies everywhere else, and both win over the code. His exchange and
GIS requirements are in [`docs/vp-feedback-2026-11-07.md`](vp-feedback-2026-11-07.md). If you find a new
conflict or gap, record it in `decisions.md` (as a decision or an open question). Never guess silently.

## 2. Golden rules (never break these)

**Double-entry ledger.** Every Done financial event creates exactly one balanced journal entry
(sum of debits = sum of credits), linked to its source record and written in the same database
transaction. Balances, the P&L and the treasury are always computed from journal lines. They are never stored.

**Only `LedgerService` posts.** Journal entries are written only through `LedgerService.postEntry` /
`reverseEntry` ([`ledger.service.ts`](../backend/src/ledger/ledger.service.ts), checks in
[`ledger.validation.ts`](../backend/src/ledger/ledger.validation.ts)). Never write `journalEntry`
or `journalLine` with Prisma directly.

**Count money once.** Transfers, handovers and reimbursements move money between places. They never
touch a P&L account, so the income or expense is counted only once, when it happens. The posting tables are in
[`transactions/posting.ts`](../backend/src/transactions/posting.ts) and
[`treasury/movement-posting.ts`](../backend/src/treasury/movement-posting.ts).

**Immutability.** A posted entry is never updated or deleted. To correct one, post a reversal entry
with a reason, plus a new entry if needed. Done records can't be edited, only reversed.

**Draft and Pending never post.** The same goes for To-Do items, budgets, forecasts, event scenarios,
amounts due on exchange participants and unpaid National Committee payables. Only **Done** reaches the ledger.

**Money is `Decimal`, never `double`.** Postgres `NUMERIC(14,3)`, Prisma `Decimal`, Dart `decimal`
([`mobile/lib/core/money/money.dart`](../mobile/lib/core/money/money.dart)). Over the API, amounts are strings
like `"798.180"`. No JS `number` and no float, not even in tests. The only currency is TND.

**Roles are enforced on the backend.** There are exactly two roles, `VP_FINANCE` and `FINANCE_MANAGER`.
They are checked by [`roles.guard.ts`](../backend/src/auth/guards/roles.guard.ts) and in the services.
The app only hides buttons. Every write is audited (actor, action, before/after) through
[`audit.service.ts`](../backend/src/audit/audit.service.ts) and
[`audit.interceptor.ts`](../backend/src/audit/audit.interceptor.ts).

**Hidden by VP decision, not dead code.** Reconcile (V2), Advance / Settle advance (V3) and Petty
Cash in deposits/withdrawals (V4) are hidden in the app by the flags in
[`mobile/lib/core/config/features.dart`](../mobile/lib/core/config/features.dart). Their backend endpoints
and spec §18 tests stay. Never delete them. Change their visibility only through those flags, with a recorded decision.

**No secrets or real participant data in git.** `.env` files are gitignored, and only `.env.example`
(with placeholders) is committed. The GIS token lives only in your own `backend/.env`. Synced
participants are real people: never commit their data, and use demo data only in screenshots, issues and test fixtures.

### The four standard examples ([m] = the member, tracked per person)

| Example | Debit | Credit | P&L effect | Treasury effect |
|---|---|---|---|---|
| A member **pays an expense personally** | Expense account | Owed to members [m] | Expense counted | None |
| The LC **reimburses** the member | Owed to members [m] | Bank / Petty Cash | None | Bank or Petty Cash goes down |
| A member **collects** income in cash | Member-held funds [m] | Revenue account | Income counted | None (not in the LC's hands yet) |
| The member **hands over** the cash | Bank / Petty Cash | Member-held funds [m] | None | Bank or Petty Cash goes up |

### Payment method → where the money is (decisions V1, A14)

The form asks only for a payment method. [`sourceFromMethod`](../backend/src/transactions/transaction-rules.ts)
turns it into the payment source the posting rules use:

| Payment method | Income | Expense |
|---|---|---|
| Bank 1 / Bank 2 (no member allowed) | That bank | That bank |
| Cash, no member | Petty Cash | Petty Cash |
| Cash + member | Member-held funds [m] (`MEMBER_HELD`) | Owed to members [m] (`PERSONAL_FUNDS`) |

## 3. Architecture

```mermaid
flowchart LR
  app["Flutter app<br/>(Android, iOS)"] -- "HTTPS + JWT<br/>JSON, money as strings" --> api
  subgraph api["NestJS API (modular monolith)"]
    guards["Auth, roles, rate limits"] --> services["Services"]
    services --> ledger["LedgerService<br/>(only writer of journal entries)"]
    services --> audit["Audit log"]
    sched["ExchangeSyncScheduler<br/>(hourly, if enabled)"] --> sync["ExchangeSyncService"]
  end
  ledger --> db[("PostgreSQL<br/>via Prisma")]
  audit --> db
  services --> db
  services -- "receipts, signed URLs" --> s3[("S3 storage<br/>(RustFS locally)")]
  sync -- "GraphQL, read-only" --> gis["AIESEC GIS API"]
  sync --> db
```

### Backend (`backend/`)

| Path | What lives there |
|---|---|
| `src/ledger/` | `LedgerService`: post and reverse balanced entries, balances. The accounting core |
| `src/transactions/` | Income and expense records, their posting rules (`posting.ts`) and status rules |
| `src/treasury/` | Transfers, deposits/withdrawals, handovers, reimbursements, opening balances, overdraft guard, reconciliation |
| `src/people/` | Members and counterparties, person balances and statements |
| `src/exchange/` | Exchange participants, GIS client and sync, scheduler, exchange payments |
| `src/attachments/`, `src/storage/` | Receipts and proof: upload checks, S3 client |
| `src/reports/`, `src/dashboard/` | P&L report and dashboard figures, computed from journal lines |
| `src/chart-of-accounts/` | The Chart of Accounts (data + tree) |
| `src/auth/`, `src/users/` | Login, JWT and refresh tokens, roles guard, user management |
| `src/audit/` | Audit log service and interceptor |
| `src/common/`, `src/config/` | Shared helpers (dates, pagination, errors), env validation |
| `prisma/` | Schema, migrations, base seed, demo seed, user scripts |
| `test/` | E2E suites (one per area plus `acceptance.e2e-spec.ts` for spec §18), fake GIS, fake storage |
| `scripts/` | GIS dry run, Docker test runner |

### Mobile (`mobile/`)

| Path | What lives there |
|---|---|
| `lib/core/api/` | Dio client, token refresh, error mapping |
| `lib/core/config/` | `API_BASE_URL` and the debug server address |
| `lib/core/money/` | Decimal money type and input formatter |
| `lib/core/layout/`, `theme/`, `widgets/` | Responsive helpers, design tokens, shared widgets |
| `lib/core/router/`, `l10n/` | Navigation and UI strings (`app_en.arb`) |
| `lib/features/<feature>/` | One folder per feature (auth, dashboard, transactions, treasury, people, operations, reports, attachments, profile), split into `data/` (API), `domain/` (models) and `presentation/` (screens, sheets) |
| `test/responsive/` | The responsive matrix: every screen and sheet at every size |

## 4. Key flows

### Mark a transaction Done
1. The app saves the form ([`transaction_form_screen.dart`](../mobile/lib/features/transactions/presentation/transaction_form_screen.dart)):
   `POST /transactions` or `PATCH /transactions/:id` with `status: DONE`.
2. [`TransactionsService.update`](../backend/src/transactions/transactions.service.ts) refuses records
   that are already Done, applies the responsible-user rule (only the VP can change it) and validates.
3. Inside one database transaction, `post()` builds the lines with `buildJournalLines`
   ([`posting.ts`](../backend/src/transactions/posting.ts)), `TreasuryGuard.assertNoOverdraw` blocks
   overdrafts, and `LedgerService.postEntry` writes the entry. The audit row is written in the same transaction.
4. Correction: `POST /transactions/:id/reverse` with a reason. This posts a reversal entry and never edits the original.

### Record an exchange payment
1. `POST /exchange/participants/:id/payments` ([`exchange.controller.ts`](../backend/src/exchange/exchange.controller.ts)).
2. [`ExchangePaymentsService.create`](../backend/src/exchange/exchange-payments.service.ts) locks the
   collection, checks the member (for cash collected by a member) and the amount.
3. [`paymentLines`](../backend/src/exchange/payment-posting.ts) reuses the transaction income rule:
   Bank → that bank, cash → Petty Cash, cash with a member → Member-held funds [m]. Then `LedgerService` posts it.
4. Reverse: `POST /exchange/payments/:paymentId/reverse`. The amount due itself never posts.

### GIS sync
1. Triggered by the hourly [`ExchangeSyncScheduler`](../backend/src/exchange/exchange-sync.scheduler.ts)
   (only when `EXCHANGE_SYNC_ENABLED=true`) or by the VP Finance with `POST /exchange/sync` (VP only).
2. [`ExchangeSyncService`](../backend/src/exchange/exchange-sync.service.ts) computes a window from the saved
   watermark ([`window.ts`](../backend/src/exchange/window.ts)) and fetches every page from
   [`gis.client.ts`](../backend/src/exchange/gis.client.ts) before writing anything.
3. Each application is mapped ([`map-application.ts`](../backend/src/exchange/map-application.ts)), deduplicated
   by application ID and upserted with its amount due ([`fee-lookup.ts`](../backend/src/exchange/fee-lookup.ts)).
   Doubtful rows are flagged for review.
4. The watermark is saved only after the whole run succeeds. A sync never posts to the ledger. Tests
   always use [`test/fake-gis.ts`](../backend/test/fake-gis.ts).

### Receipt upload
1. The app picks a photo or PDF ([`receipt_picker_sheet.dart`](../mobile/lib/features/attachments/presentation/receipt_picker_sheet.dart))
   and sends `POST /transactions/:id/attachments` (or `/exchange/payments/:paymentId/attachments`).
2. [`AttachmentsService.upload`](../backend/src/attachments/attachments.service.ts) checks the size
   (10 MB maximum) and the real file type from its bytes ([`file-type.ts`](../backend/src/attachments/file-type.ts)),
   then stores the file in S3 ([`s3-object-storage.ts`](../backend/src/storage/s3-object-storage.ts)).
3. The attachment row and its audit entry are written in one transaction. If that fails, the stored file is deleted.
4. `GET /attachments/:id/url` returns a short-lived signed link to view the file.

## 5. Run, test, debug

| Goal | Command (from the repo root) |
|---|---|
| Backend with hot reload in Docker | `docker compose --env-file backend/.env --profile dev up -d --build` |
| Follow its logs | `docker compose --env-file backend/.env logs -f api-dev` |
| All backend checks in Docker | `docker compose --env-file backend/.env --profile test run --rm backend-test` |
| Backend natively | `docker compose --env-file backend/.env up -d`, then `cd backend && npm run start:dev` |
| App on the emulator | `cd mobile && flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000` |
| Mobile checks | `cd mobile && flutter analyze && flutter test` |

Details: [CONTRIBUTING.md §5](../CONTRIBUTING.md#5-developer-setup) for the backend,
[mobile/README.md](../mobile/README.md#point-the-app-at-the-dev-backend) for the app (USB phone, Wi-Fi, login-screen address).

**Demo logins** (with `SEED_DEMO=true` or `npm run seed:demo`): `vp.demo@finbardo.local` (VP Finance)
and `fm.demo@finbardo.local` (Finance Manager), password `demo-password-2026`.

| Problem | Fix |
|---|---|
| `required variable S3_ACCESS_KEY is missing` | Pass `--env-file backend/.env` and fill `S3_*` in `backend/.env` |
| Port 3000 already in use | Run only one API: stop the `app` or `dev` profile, or `npm run start:dev` |
| Can't log in after a fresh start | No user yet: set `FIRST_VP_*` in `backend/.env` and restart, or set `SEED_DEMO=true` |
| No reload after saving on Windows | Edit the files inside the bind-mounted repo. Polling is on, so wait about 5 s and check `logs -f api-dev` |
| A new package isn't found in Docker | Restart `api-dev`: it runs `npm ci` when `package-lock.json` changed |
| Phone can't reach the API | Run `adb reverse tcp:3000 tcp:3000` again after reconnecting, or allow TCP 3000 in the firewall |
| Receipt photos don't open on the phone | `adb reverse tcp:9000 tcp:9000`, or set `S3_PUBLIC_ENDPOINT=http://<PC-IP>:9000` |
| E2E tests fail on the database | Postgres must be running. The suites recreate `finbardo_test` on every run |
| Prisma client out of date after a schema change | `npx prisma generate` (natively), or restart `api-dev` |

## 6. How to contribute

- **One task per branch**, named `feat/<short-topic>`, `fix/…`, `docs/…`, `chore/…` or `test/…`.
- **Pull request for everything**, merged with **squash merge**, with a Conventional Commits title
  (`feat(exchange): …`).
- **Green CI before merging. This is the agreed rule, even for admins**: no bypassing branch protection.
- Fill in the PR checklist ([`.github/pull_request_template.md`](../.github/pull_request_template.md)):
  tests, responsive matrix, decisions recorded, secret scan, screenshots of UI changes with demo data only.
- **Tests are required.** Every feature ships with tests. Each row of the spec §18 acceptance table has an automated test
  ([`acceptance.e2e-spec.ts`](../backend/test/acceptance.e2e-spec.ts)). Ledger tests check that entries
  balance and that nothing is counted twice.
- **Every new or changed screen or sheet** follows the responsive rules in
  [`mobile/README.md`](../mobile/README.md) and is added to
  [`responsive_matrix_test.dart`](../mobile/test/responsive/responsive_matrix_test.dart) in the same PR.
- **Spec questions**: don't guess. Record the decision or the open question in [`docs/decisions.md`](decisions.md).
- **Claude Code**: [`CLAUDE.md`](../CLAUDE.md) at the repo root is loaded automatically into every
  Claude Code session, so its rules bind the assistant too. With it, the assistant never runs git
  commit/push/rebase or creates PRs, suggests commit messages without attribution lines, and scans
  the diff for secrets first. Change CLAUDE.md only through a PR, like code.

## 7. Where things are documented

| Document | What it's for |
|---|---|
| [`CLAUDE.md`](../CLAUDE.md) | Project rules: money, ledger, roles, audit, tests, conventions |
| [`docs/spec.pdf`](spec.pdf) | The functional spec (v5.0), with the acceptance table in §18 |
| [`docs/decisions.md`](decisions.md) | Decisions (D, V, A) and open questions (Q) |
| [`docs/code-review.md`](code-review.md) | Code review findings and deferred upgrades (§5) |
| [`docs/gap-analysis-2026-11-07.md`](gap-analysis-2026-11-07.md) | What the VP feedback changes compared with the spec |
| [`docs/vp-feedback-2026-11-07.md`](vp-feedback-2026-11-07.md) | The VP's exchange and GIS requirements |
| [`docs/status-report.md`](status-report.md) | Progress status |
| [`CONTRIBUTING.md`](../CONTRIBUTING.md) | Run-only setup for testers and the developer setup |
| [`README.md`](../README.md) | Repository overview, backend commands, API error format |
| [`mobile/README.md`](../mobile/README.md) | Flutter setup, devices and the responsive rules |

## 8. Glossary

| Term | Meaning |
|---|---|
| **AIESEC** | Global youth organisation running international exchanges |
| **LC** | Local Committee. Here, AIESEC in Bardo (GIS ID 1270) |
| **MC / NC** | Member Committee, the National Committee of AIESEC in Tunisia. The LC owes it a share of exchange fees |
| **VP / VP Finance** | Vice President Finance of the LC. Role `VP_FINANCE`, with full rights |
| **Finance Manager** | Finance team member. Role `FINANCE_MANAGER` |
| **OGX / ICX** | Outgoing exchange (Bardo members going abroad) / Incoming exchange (participants hosted by Bardo) |
| **GV, GTa, GTe** | Programmes: Global Volunteer, Global Talent, Global Teacher. Combined with the direction as OGV, IGTA… |
| **EP** | Exchange Participant |
| **APD** | "Approved": the application status at which OGX participants are imported |
| **Realization** | The exchange actually started. ICX participants are imported when realized |
| **GIS / EXPA** | AIESEC's Global Information System and its GraphQL API |
| **P&L** | Profit and loss: revenue minus expenses over a period, computed from journal lines |
| **Journal entry / line** | One balanced posting, and its debit or credit rows on accounts |
| **Control account** | A balance-sheet account tracked per person, e.g. Owed to members [m] |
| **Owed to members** | What the LC owes members who paid with their own money. Cleared by a reimbursement |
| **Member-held funds** | LC money that a member collected and still holds. Cleared by a handover |
| **Member advances** | LC money given to a member in advance |
| **Treasury location** | Bank 1, Bank 2 or Petty Cash |
| **Suspense / Treasury corrections** | Temporary account for corrections whose cause is not known yet |
| **Draft / Pending / Done** | Record status. Only Done posts |
| **Reversal** | An entry with the opposite lines of a posted entry, plus a reason. The only way to correct one |
| **Watermark** | The last date a GIS sync stream has fully processed. The next run starts from it, with an overlap |
