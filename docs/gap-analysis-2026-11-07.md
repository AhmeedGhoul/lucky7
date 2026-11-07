# Gap analysis — VP Finance feedback (2026-11-07)

Source: `docs/vp-feedback-2026-11-07.md` (the VP's notes plus the "GIS integration" document, sections 1–10).
Rule: the VP is the client. Where the VP's requirements conflict with `docs/spec.pdf` v5.0, the VP's requirements win. The VP's logic is not changed here, only mapped onto the code.
This is a report. No code was changed.

## 0. Blocking findings (act before any other work)

1. **The live GIS API token is written in plain text in `docs/Task2.txt` (section 3.2).** The file is untracked and not in `.gitignore`, so `git add .` would commit it. Redact that line (or move the file out of the repo) before committing. The token was shared in a document, so ask AIESEC to rotate it. This report never quotes it.
2. **`backend/.env` has no `EXPA_API_TOKEN`, `EXPA_API_URL` or `EXPA_LC_ID`.** Today it only has PORT, NODE_ENV, DATABASE_URL and the JWT settings. All three must be added, and `backend/src/config/env.validation.ts` must accept them. They should be optional while the sync feature flag is off.

---

## 1. Requirement by requirement

### R1 — Transaction form: member field instead of a "collected by a member" source (size M)
- **Exists today:**
  - Payment sources: `PaymentSource` (BANK_1, BANK_2, PETTY_CASH, PERSONAL_FUNDS, MEMBER_HELD, MEMBER_ADVANCE) in `backend/prisma/schema.prisma`.
  - Allowed per type: `backend/src/transactions/transaction-rules.ts:27-34`.
  - Posting: `moneySide()` in `backend/src/transactions/posting.ts`.
  - Mobile: the source dropdown is in `mobile/lib/features/transactions/presentation/transaction_form_screen.dart` (~l.317). The member picker only shows when `source.needsMember` (~l.357) and is sent as `receivedByMemberId` / `paidByMemberId`.
  - Tests: `transaction-rules.spec.ts`, `posting.spec.ts`, `backend/test/transactions.e2e-spec.ts`, `acceptance.e2e-spec.ts` rows 4, 5, 11 and 13, and `mobile/test/features/transactions/transaction_form_test.dart`.
- **Backend:**
  - Accept a new `paymentMethod` (BANK_1 | BANK_2 | CASH) plus an optional member. Derive `paymentSource` with one pure function (see §3).
  - Keep accepting `paymentSource` for compatibility and old records. The ledger and posting do not change.
- **Mobile:**
  - The dropdown offers Bank 1 / Bank 2 / Cash.
  - The member field is visible by default and hidden only when a bank is chosen. Choosing a bank clears it.
  - Labels: "Collected by member" for income, "Paid by member" for expense. Always optional.
- **Risks:**
  - An expense "paid by member" is ambiguous: from their own pocket (PERSONAL_FUNDS) or from LC cash they collected (MEMBER_HELD, decision D2).
  - Editing old records that used MEMBER_ADVANCE.

### R2 — Description field higher (S)
- **Exists:** the description field sits near the end of the form (~l.418).
- **Change:** mobile only. Move it right after Amount/Account.
- **Tests:** update the form widget test and the responsive matrix entry.
- **Risk:** none.

### R3 — Receipts: upload a file or take a picture (M)
- **Exists:** the `Attachment` model (one owner FK, CHECK) and S3 vars in `backend/.env.example`. There is **no upload endpoint, no storage service and no download URL**. Mobile has a disabled "coming soon" proof field (~l.424) and no `image_picker` / `file_picker`.
- **Backend:**
  - A `storage` module (S3/MinIO client).
  - `POST /transactions/:id/attachments` (multipart, size and type limits), `GET …/attachments/:id` (short-lived signed URL) and delete-before-Done only.
  - Audited. Linking to treasury movements later.
- **Mobile:** camera and file picker, image compression, upload progress, a thumbnail on the detail screen. Add camera/photo permissions (iOS Info.plist and Android).
- **Risks:**
  - File size and type limits and retention are still open (spec §19).
  - Personal data in photos.
  - Uploading a proof on a Done (immutable) record: allowed as an addition, never a replacement.

### R4 — Remove Reconcile (S)
- **Exists:**
  - Backend: `backend/src/treasury/reconciliation.{controller,service}.ts` and `reconciliation.service.spec.ts`.
  - Mobile: `treasury/presentation/reconciliation_screens.dart`, the `open-reconciliations` button and the `reconcile` action in `treasury_screen.dart` (~l.45, ~l.294), routes `reconciliations/*`.
  - Acceptance row 18: `acceptance.e2e-spec.ts:473`.
- **Change:** mobile hides the button, the action and the routes behind the `reconciliation` flag (off). The backend stays as is.
- **Risks:**
  - A reconciliation that is still *Under investigation* stays open with no UI to resolve it.
  - The Cash Shortage / Theft loss can no longer be recorded from the app (the VP should say how a theft gets recorded).

### R5 — Remove Advance and Settle advance (S)
- **Exists:** `POST /treasury/advances` and `/advance-returns`, `OperationKind.advance` / `advanceReturn`, the actions in `treasury_screen.dart` (~l.282-291), the `memberAdvances` card and the MEMBER_ADVANCE source. Row 17: `acceptance.e2e-spec.ts:443`.
- **Change:** mobile hides these behind the `advances` flag. MEMBER_ADVANCE also drops out of the form, which R1 already covers. Backend unchanged.
- **Risk:** existing outstanding advances could never be settled. Proposal: keep "Return advance" and the advance card visible while any advance balance is above 0.

### R6 — Withdrawal: no Petty Cash, simpler reasons and form (S)
- **Exists:**
  - `POST /treasury/withdrawals`.
  - Natures: transfer / loanRepayment / correction (`treasury/domain/operation.dart`).
  - Form: `movement_form_screen.dart`.
- **Change:**
  - Mobile: the "from" choices become Bank 1 / Bank 2 only.
  - Fewer reasons, with plain words, e.g. "Cash for the LC (to Petty Cash)", "Loan repayment" and "Correction". The exact list needs the VP.
  - One screen, fewer fields.
  - Backend: optionally reject PETTY_CASH as the source of a withdrawal.
- **Risk:** "simplify the reasons" is vague, so the list must be confirmed before building it.

### R7 — Deposit: no Petty Cash (S)
- **Change:** same as R6 for deposits. Mobile offers Bank 1 / Bank 2 only, plus an optional backend validation.
- **Risk:** cash entering Petty Cash from outside (a loan paid in cash) now has no path. Should it go to a bank, or through income?

### R8 — Friendlier, clearer UI; optional board-game theme (L)
- **Exists:**
  - Theme tokens: `mobile/lib/core/theme/tokens/*` (brand, colors, hero, typography, dimens).
  - `app_theme.dart`, contrast tests in `mobile/test/core/contrast_test.dart`, the responsive matrix and the design-system screen.
- **Change:**
  - UX pass: plainer labels, fewer fields per screen, helpful empty states, confirmation summaries.
  - An *original* second theme as a token set (a "board game" feel: tile cards, bold colours, playful icons). It must not use Monopoly or Hasbro names, logos, board art, or their colour and layout scheme.
  - Chosen per user in Profile and stored locally.
- **Risks:**
  - IP: the theme must be clearly original.
  - Each theme roughly doubles the screens to check, so add a theme axis to the responsive matrix.
  - Keep WCAG contrast in both themes.

### R9 — GIS exchange sync (L)
- **Exists:**
  - Nothing but the building blocks: `JournalSourceType.EXCHANGE_PAYMENT`, `AuditSource.API_SYNC`, the `EXCHANGE_RECEIVABLES` control account and the six Partner/Program Fee revenue accounts (`chart-of-accounts.data.ts`).
  - Decisions A2, A3 and A6. No `@nestjs/schedule`.
- **Change:** a new backend `exchange` module (see §4–5). Mobile has a sync status card and a "Sync now" button for VP Finance.
- **Risks:**
  - Token handling (§0).
  - The 3000-per-page limit and API behaviour (timeouts, rate limits).
  - Watermark bugs could miss applications.
  - GIS status changes after approval.
  - The OGX query in §4.2 does not request the slot dates that §4.3 lists.

### R10 — Payment method Bank 1 / Bank 2 / Cash with an optional "Collected by" (S, after R1/R9)
- **Change:** the same mapping as R1, applied to exchange payments (§3, §4). The cash-holder field is hidden for banks and optional for cash.
- **Risk:** none beyond R1.

### R11 — "Operations" tab for exchange participants (L)
- **Exists:** nothing. Navigation is in `mobile/lib/core/router/app_shell.dart` and `app_router.dart`.
- **Change:**
  - New tab: a list of participants filtered by category, duration and payment status, with search.
  - A detail screen with the GIS data, amount due, payments and a "Record payment" sheet (R10).
  - Links to the P&L account drill-down and to the Transactions list (§2, conflict C5).
  - Backend: list, detail and payment endpoints.
- **Risks:** scope creep, and making sure the P&L and dashboard never count a payment twice.

---

## 2. Conflicts with the spec, decisions and §18 — how to handle them

Handling, as the user prefers:
- **Hide in the UI behind feature flags. Keep the backend code and tests. Record each conflict as a VP decision in `docs/decisions.md`** (new section "VP decisions", V1…).
- The flags live in one place in the mobile code (`core/config/features.dart`) and default to the VP's choice.
- Backend endpoints stay live and stay protected by role.
- The §18 tests stay green. Each affected test gets a comment: "UI hidden by VP decision Vx; ledger behaviour still guaranteed".

| # | Spec / decision | VP requirement | Handling | Proposed decision |
|---|---|---|---|---|
| C1 | §4.1/§4.2: five payment sources; §18 rows 4, 5, 11, 13 | R1/R10: three methods plus an optional member | Mapping layer (§3); ledger unchanged; rows still pass | V1 |
| C2 | §6.3 reconciliation; §18 row 18 | R4: remove Reconcile | Flag `reconciliation` off; backend and row-18 test kept | V2 |
| C3 | §5.4 advances; §18 row 17; D2 (MEMBER_ADVANCE) | R5: remove Advance / Settle | Flag `advances` off; return still possible while a balance is > 0; row-17 test kept | V3 |
| C4 | §6.2 deposits and withdrawals incl. Petty Cash flows | R6/R7: no Petty Cash in deposit or withdrawal | Mobile only offers banks; transfers between banks and Petty Cash stay (row 16 holds) | V4 |
| C5 | §4: the manual book "does not receive automatic entries" from the exchange API | R11: "link it with P&L and other transactions" | Exchange payments stay in their own records (no FinancialEvent copy). The Transactions list *shows* them as read-only rows of type "Exchange payment" that open the participant. P&L includes them once, through the journal | V5 (to confirm, Q6) |
| C6 | §7.3 contract status Yes/No | VP §9 doesn't mention it | Keep it as an optional field; ask | Q4 |
| C7 | A6: CSV import until API access; Q3 open | VP gives the API (GIS GraphQL, Application ID) | A6 replaced by the API; Q3 answered: provider GIS, stable ID = Application ID, fields as in VP §4.3/§5.3 | V6 |
| C8 | §7.1 liability: outgoing APD, incoming realization | Same (OGX approved, ICX realized) | No conflict; the VP's document confirms it | — |
| C9 | A10: dashboard exchange tile "coming soon" | R11 | Show real exchange figures once P7 ships | V7 |

---

## 3. R1 / R10 → existing ledger and payment sources

This is a pure mapping. The `PaymentSource` enum, the posting rules and the control accounts all stay as they are. One backend function `sourceFromMethod(type, method, memberId)` with unit tests covers the six rows:

| Type | Method | Member | `PaymentSource` | Journal entry (balanced) | Later movement (no P&L) |
|---|---|---|---|---|---|
| Income | Bank 1 / Bank 2 | hidden | BANK_1 / BANK_2 | Dr Bank n / Cr revenue | — |
| Income | Cash | none | PETTY_CASH | Dr Petty Cash / Cr revenue | — |
| Income | Cash | member m | MEMBER_HELD | Dr Member-held funds [m] / Cr revenue | Handover: Dr location / Cr Member-held [m] |
| Expense | Bank 1 / Bank 2 | hidden | BANK_1 / BANK_2 | Dr expense / Cr Bank n | — |
| Expense | Cash | none | PETTY_CASH | Dr expense / Cr Petty Cash | — |
| Expense | Cash | member m | PERSONAL_FUNDS | Dr expense / Cr Owed to members [m] | Reimbursement: Dr Owed [m] / Cr location |

Refunds (contra-revenue, D1) use the same table with the sides swapped, as they do today.

**Count once holds:**
- Revenue and expense are posted exactly once, by the Done transaction or the exchange payment.
- Handovers and reimbursements only move between a control account and a location, so they have no P&L effect.
- Tests: assert balanced entries and an unchanged P&L after handover or reimbursement, for every row.

**Edge cases to confirm with the VP:**
- An expense paid by a member *from cash they collected for the LC*. Today that is MEMBER_HELD (D2); R1 doesn't offer it. Options: (a) always PERSONAL_FUNDS, then the member hands over the held cash and gets reimbursed (more steps, still correct), or (b) a small "from the money they collected" toggle. Recommended: ask.
- No method chosen yet (Draft): the member field shows (the VP said "by default"). For Done, a method is required.
- The existing D3 guard (no overdraft) still applies to Petty Cash and to member-held funds.

---

## 4. Data model proposal (exchange participants and payments)

Reuses the ExchangeCollection idea, the §7.2/A3 fee table, the A2 revenue mapping, ledger posting and `EXCHANGE_PAYMENT`. Money is `Decimal(14,3)`.

```prisma
enum ExchangeDirection { OGX ICX }
enum ExchangeProgramme { GTA GTE GV }
enum ExchangeCategory  { OGTA OGTE OGV IGTA IGTE IGV }   // direction + programme (VP §6)
enum ExchangeDuration  { SHORT MID LONG }                // from opportunity_duration_type (VP §6)
enum ExchangePaymentMethod { BANK_1 BANK_2 CASH }

model ExchangeParticipant {            // GIS data, written only by the sync (VP §4.3, §5.3, §9)
  id              String   @id @default(uuid()) @db.Uuid
  applicationId   String   @unique     // dedupe key (VP §4.4, §5.4)
  gisPersonId     String               // Applicant ID
  fullName        String
  direction       ExchangeDirection
  programme       ExchangeProgramme
  category        ExchangeCategory
  duration        ExchangeDuration?    // null if GIS sends an unknown value -> flagged
  gisStatus       String               // current_status, refreshed every sync
  homeLc String?  homeMc String?  hostLc String?
  opportunityId   String   opportunityTitle String
  dateApproved    DateTime?  dateRealized DateTime?  gisCreatedAt DateTime?
  slotStart       DateTime? @db.Date  slotEnd DateTime? @db.Date  experienceEnd DateTime? @db.Date
  raw             Json                 // last GIS payload, for audit/debug
  needsReview     Boolean  @default(false)   // status regressed, unknown duration...
  firstSeenAt     DateTime @default(now())  lastSeenAt DateTime
  personId        String?  @db.Uuid    // optional link to Person (OTHER) for statements
  collection      ExchangeCollection?
  @@index([category]) @@index([dateApproved]) @@index([dateRealized])
}

model ExchangeCollection {             // the amount-due record: NEVER posts (spec §7.1)
  id              String  @id @default(uuid()) @db.Uuid
  participantId   String  @unique @db.Uuid
  expectedAmount  Decimal? @db.Decimal(14,3)  // null = "to be set" (A3)
  feeRateId       String?  @db.Uuid           // which fee row produced it
  revenueAccountId String  @db.Uuid           // A2 mapping: Partner Fee (in) / Program Fee (out)
  contractSigned  Boolean?                    // §7.3, to confirm (Q4)
  createdAt DateTime @default(now())  updatedAt DateTime @updatedAt
  payments        ExchangePayment[]
  // paid, outstanding and status (UNPAID / PARTIAL / PAID) are computed, never stored
}

model ExchangePayment {                // Finance team input (VP §8); posts one journal entry
  id              String  @id @default(uuid()) @db.Uuid
  collectionId    String  @db.Uuid
  amount          Decimal @db.Decimal(14,3)   // > 0; sum <= expectedAmount (Q2)
  date            DateTime @db.Date
  method          ExchangePaymentMethod
  collectedByMemberId String? @db.Uuid        // only when CASH, optional (VP §8.2)
  responsibleUserId String @db.Uuid
  reversedAt      DateTime?                   // correction = reversal entry, never delete
  createdById String @db.Uuid  createdAt DateTime @default(now())
  attachments     Attachment[]                // proof optional, never blocks (§7.3)
}

model ExchangeFeeRate {                // §7.2 / A3; VP only, audited
  id String @id  category ExchangeCategory  duration ExchangeDuration?
  amount Decimal @db.Decimal(14,3)  effectiveFrom DateTime @db.Date
  @@unique([category, duration, effectiveFrom])
}  // seeded: IGTA/IGTE Short 250, Mid 320, Long 350

model ExchangeSyncState { stream ExchangeDirection @id  watermark DateTime?  lastSuccessAt DateTime? }
model ExchangeSyncRun {               // the sync log
  id String @id  stream ExchangeDirection  trigger String  // CRON | MANUAL
  startedAt DateTime  finishedAt DateTime?  windowFrom DateTime  windowTo DateTime
  pages Int  fetched Int  inserted Int  updated Int  unchanged Int  flagged Int
  status String  error String?  triggeredById String? @db.Uuid
}
```

**Posting a payment** (inside one transaction, `sourceType = EXCHANGE_PAYMENT`, `sourceId = payment.id`):
- Debit: Bank 1, Bank 2, Petty Cash (CASH, no member) or Member-held funds [m] (CASH with a member). This is the same table as §3, income rows.
- Credit: `collection.revenueAccountId`.
- Reversal: the mirror entry plus `reversedAt`, with a reason, audited.
- The obligation itself never posts, so the `EXCHANGE_RECEIVABLES` control account stays unused (no accrual). P&L recognises income only when payment is received (§7.3, §18 rows 19, 20, 28).
- A handover from the member reuses the existing `POST /treasury/handovers` (row 29).

**Creating the obligation:**
- Created at insert time (OGX when approved, ICX when realized), with the fee looked up by category, duration and date.
- No rate found → `expectedAmount = null`, flagged for the VP.
- A later fee-table change never rewrites existing obligations.

---

## 5. Sync design in NestJS (replaces Google Sheets / Apps Script)

**Module `backend/src/exchange/`:** `gis.client.ts`, `exchange-sync.service.ts`, `exchange-sync.scheduler.ts`, `exchange.controller.ts`, plus pure helpers (`map-application.ts`, `window.ts`) that carry most of the unit tests.

**Client:**
- POST `EXPA_API_URL` with `Authorization: <EXPA_API_TOKEN>`, JSON in and out.
- The query is a constant; dates, LC id and page go in GraphQL **variables** (no string building).
- LC id from `EXPA_LC_ID`, not hard-coded 1270.
- The OGX query also requests `slot { start_date end_date }`, which VP §4.3 lists but the §4.2 query omits.
- Timeouts, retry with backoff on 5xx and 429.
- The token is read only through ConfigService, never logged (logger redaction plus a test), never stored in the sync log or errors, never sent to mobile.

**Run (per stream, OGX and ICX separately, VP §7):**
1. Take a Postgres advisory lock for the stream. If another run holds it, skip this run.
2. Window:
   - `from` = 1st of the current month 00:00 Africa/Tunis when there is no watermark (full fetch), otherwise `watermark − overlap`. The overlap defaults to 48h and is configurable.
   - `to` = now.
   - The date field is `date_approved` (OGX) or `date_realized` (ICX).
3. Fetch page 1, then every page until `paging.total_pages` (per_page 3000).
4. For each application, map the fields: category from direction + programme, duration from `duration_type`. Unknown values set `needsReview`.
5. Upsert by `applicationId` in a DB transaction:
   - New → insert the participant and its collection, audited as `API_SYNC`.
   - Existing → update only the GIS fields, `gisStatus` and `lastSeenAt`. **Never touch collections or payments, never delete.**
   - Status regression (e.g. withdrawn after approval) → `needsReview = true`, kept, payments kept.
6. Watermark = **max date observed in the fetched results**, not only the inserted ones. Save it only if the whole run succeeded, so a failed run retries the same window.
7. Write the `ExchangeSyncRun` row with counts, window and error.

**Triggers:**
- `@nestjs/schedule` cron, with an env-configurable interval (e.g. hourly), disabled when the `EXCHANGE_SYNC` flag is off.
- `POST /exchange/sync` (VP_FINANCE only; FINANCE_MANAGER gets 403) runs both streams now.
- `GET /exchange/sync-runs` returns the log.
- Mobile shows "Last synced …" and the result.

**Why the overlap is safe:** dedupe by Application ID makes re-reading the overlap harmless. Applications sharing the same timestamp as the watermark are never lost.

---

## 6. Navigation (6 destinations)

Recommended, matching the user's preference:
- Bottom bar (rail on tablets): **Home · Transactions · Operations · Treasury · People**. That is 5 items; Material recommends at most 5.
- **More** becomes a profile/avatar icon in Home's app bar, opening `/profile` with: account, Users (VP only), Theme (R8), sync status (VP only), design system (debug), sign out.
- Router: a new `Routes.operations` branch in `app_router.dart`. `/more/*` routes redirect to `/profile/*`.
- `AppShell.destinations` is updated, and `guards_test.dart` plus the responsive matrix get the new screens.
- Risk: users lose the visible "More" tab, so the profile icon needs a clear label/tooltip. Large text sizes with 5 labels must be checked in the matrix.

---

## 7. Gaps in the VP's document to confirm

| # | Question |
|---|---|
| Q1 | **Amount due** for every category × duration. Only iGTa/iGTe are known (250/320/350). What about iGV, oGV, oGTa and oGTe? |
| Q2 | **Partial payments**: allowed, and can the total ever exceed the amount due? |
| Q3 | **Payment date**: entered by Finance (default today), or something else? |
| Q4 | **Contract status** (spec §7.3, Yes/No): keep it? Is it entered by hand? |
| Q5 | **Cancelled / withdrawn / rejected** applications after APD or realization: does the obligation stay, become zero, or get flagged for review? And what about money already paid (refund through D1)? |
| Q6 | Should exchange payments **appear in the Transactions list** (read-only), or only in Operations and P&L? |
| Q7 | Expense **"paid by member"**: always their own money (LC owes them), or sometimes LC cash they collected? |
| Q8 | **Existing advances and open reconciliations**: how should they be closed once these features are hidden? How is a Petty Cash theft recorded now? |
| Q9 | **Withdrawal reasons** after "simplify": what exact list? |
| Q10 | Cash into or out of **Petty Cash from outside** (deposit or withdrawal) is no longer possible: is that intended? |
| Q11 | **Theme**: is an original "board-game" look acceptable (no Monopoly or Hasbro elements)? Optional or default? |
| Q12 | **Receipts**: allowed file types, max size, retention (spec §19). |
| Q13 | **Sync frequency** and who may press "Sync now" (proposed: VP Finance only). |
| Q14 | Do ICX participants with no Bardo payment (e.g. paid to another entity) still get an obligation? |
| Q15 | Should GIS participants be linked to People (Other Persons) so they show in person statements? |

---

## 8. Implementation plan (small phases, each with its tests)

| Phase | Scope | Tests |
|---|---|---|
| P0 | Token hygiene (§0); EXPA_* in `env.validation.ts` (optional while the flag is off); VP decisions V1–V7 and questions in `decisions.md` | `env.validation.spec.ts` |
| P1 | Mobile feature flags; hide Reconcile (R4), Advance/Settle (R5, return kept while balance > 0), Petty Cash in deposit/withdrawal (R7 and that part of R6) | Widget tests flags on and off; treasury tests; responsive matrix; backend §18 rows 17/18 still green |
| P2 | R2 + R1: `paymentMethod` + member → `paymentSource` on the backend; new form | Unit tests for the 6 rows (§3); e2e: balanced entries, count once after handover/reimbursement; acceptance rows 4, 5, 8–14; form widget tests; matrix |
| P3 | R6 simplified withdrawal (after Q9) | Movement form tests; treasury e2e |
| P4 | R3 storage module, upload/download endpoints, camera and file picker | e2e with MinIO (docker-compose) or a mocked S3; size/type rejection; audit; mobile picker tests; matrix |
| P5 | Exchange schema, fee table + seed, A2 mapping, read endpoints | Migration; fee lookup (effective date, missing → null + flag); category/duration mapping |
| P6 | GIS client + sync service + cron + `POST /exchange/sync` + sync log | Fixture-driven (no real API): pagination, dedupe, first run from the 1st of the month, overlap, watermark = max observed, failure keeps the watermark, status update keeps payments, never deletes, lock, VP-only manual sync, token never logged |
| P7 | Exchange payments (R10), posting `EXCHANGE_PAYMENT`, reversal, handover reuse | §18 rows 19, 20, 21, 28, 29; balanced; partial/full status; overpay rule; P&L counted once; dashboard |
| P8 | Operations tab, navigation (5 tabs + profile), Transactions list read-only exchange rows (after Q6) | Router/guard tests; Operations list/detail/payment-sheet widget tests; matrix |
| P9 | R8 UX pass + optional original theme | Contrast tests per theme; matrix with a theme axis; golden spot-checks |

Order rationale: P1–P3 are quick wins the VP will notice. P4 is independent. P5–P7 build the exchange core before its UI (P8). The theme (P9) comes last, so it isn't redone after the layout changes.
