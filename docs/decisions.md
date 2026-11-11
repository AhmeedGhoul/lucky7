# Decisions and open questions (VP Finance)

Decisions taken about the spec, and questions still waiting for an answer.
When the spec and code disagree, the spec wins; these entries fill the spec's gaps.

## Decisions

### D1. Refunds and discounts (decided 2026-11-04)
Question: should a refund be entered as negative income or as an expense?
Decision: a refund is an *Income* transaction on a contra-revenue account
(e.g. "iGV Refunds & Returns"). Money leaves the selected location and net revenue goes down
(Dr contra account / Cr location). The mobile UI labels it "Refund / Discount" and the payer
field "Refunded to". Discounts that are only a price reduction (no cash returned) will be
handled in the Exchange module by lowering the expected amount.

### D2. Spending collected money (decided 2026-11-04)
An expense paid from money a member collected uses payment source `MEMBER_HELD` (reduces
Member-held funds); an expense paid from an advance uses `MEMBER_ADVANCE` (reduces Member
advances). They are separate balances.

### D3. No book overdraft (decided with the user)
Bank 1, Bank 2, Petty Cash, member-held funds, advances and amounts owed can never go below zero
(enforced by `TreasuryGuard`).

### D4. Mobile app ID (decided 2026-11-05)
App ID org.aiesec.finbardo (to confirm with the supervisor before any store release; it can never change after publishing).

### D5. Suspense and loans on the Treasury screen (decided 2026-11-05)
A deposit or withdrawal with nature *Correction* posts against "Internal | Treasury corrections
(suspense)"; a *Loan* posts against "Loans payable" for the lender (spec §6.2: neither is income or
expense). The mobile Treasury tab shows each one, only when non-zero, as a separate control card
with a one-line explanation, never added into the treasury total. Suspense is meant to go back to
zero: find the cause, record the real transaction and reverse the correction.
Each location's "opening balance already set" flag comes from `GET /treasury/balances`
(`openingBalanceSet`), and the per-person lists from `GET /treasury/member-positions`.

### D6. Leaked GIS token (decided 2026-11-07)
The GIS (EXPA) API token was briefly pushed to the private repository (commits `997e8d4`, `0bc0f71`).
We keep using it during development, and it **must be rotated before release** (blocking item in
`docs/code-review.md` §0, together with an optional history rewrite). The token lives only in `backend/.env`,
is read through env validation, and is never printed or logged.

## VP decisions

Decided by the VP Finance on 2026-11-07 (`docs/vp-feedback-2026-11-07.md`, mapped in
`docs/gap-analysis-2026-11-07.md` §2). Where they conflict with the spec, the VP wins. Hidden features
stay in the backend (endpoints live and role-protected) and their §18 tests stay green; the mobile app
hides them through `mobile/lib/core/config/features.dart`.

### V1. Payment method instead of payment source (C1, R1/R10)
The form offers Bank 1 / Bank 2 / Cash plus an optional member. The backend turns it into the existing
`PaymentSource` with one pure mapping (gap analysis §3). The ledger and §18 rows 4, 5, 11 and 13 do not change.
Done in phase P2 (2026-11-07):
- `sourceFromMethod` in `backend/src/transactions/transaction-rules.ts`; Cash + member on an expense is
  always `PERSONAL_FUNDS` (A14). The API accepts `paymentMethod` or the old `paymentSource`, never both, and
  returns `paymentMethod` on every record.
- A Draft may name a member before a method is chosen. A method is required only for Done.
- Old records (an expense from `MEMBER_HELD`, or `MEMBER_ADVANCE`) show as Cash, keep their source when
  saved untouched, and can still be reversed. Changing their method or member applies the new mapping.

### V2. No Reconcile in the app (C2, R4)
Flag `reconciliation` is off. The Reconcile actions, routes and attention row are hidden. The backend and
§18 row 18 are kept.

### V3. No Advance / Settle advance in the app (C3, R5)
Flag `advances` is off. "Advance" and the "Member advance" payment source are hidden. "Return advance" and the
advances card stay visible while any advance balance is above zero, so existing advances can be closed.
The backend and §18 row 17 are kept.

### V4. No Petty Cash in deposits and withdrawals (C4, R6/R7)
Flag `pettyCashDepositWithdrawal` is off: deposits and withdrawals only offer Bank 1 / Bank 2. The backend
rejects `location = PETTY_CASH` for a deposit or withdrawal unless `TREASURY_PETTY_CASH_DEPOSITS_ENABLED=true`.
Transfers still move cash to and from Petty Cash (§18 row 16 holds).

### V5. Exchange payments shown in Transactions (C5, R11) — to confirm (Q6 below)
Exchange payments stay in their own records. The Transactions list shows them as read-only rows, and the
P&L counts them once, through the journal.
Implemented in P8 behind the mobile flag `Features.exchangeInTransactions` (on by default): the rows come from
`GET /exchange/payments`, carry an "Operations" badge and open the participant. The list's daily and period
totals still come only from Done transactions, so an exchange payment is never added to them. The rows are
hidden when a filter could not match an exchange payment (Expense, status, account, person, payment source,
proof) and when the list is sorted by amount. Turning the flag off is enough if the answer to Q6 is "no".

### V6. Exchange data from the GIS API (C7)
This replaces A6 (CSV import). Provider: GIS GraphQL API (`EXPA_API_URL`, `EXPA_API_TOKEN`, `EXPA_LC_ID`,
switched by `EXCHANGE_SYNC_ENABLED`). Stable ID: the Application ID. Fields as in VP §4.3/§5.3. This answers Q3.

### V7. Real exchange figures on the dashboard (C9)
The "coming soon" exchange tile (A10) shows real figures once phase P7 ships.
Done in P8: Home shows an "Exchange amounts due" card (still to collect, number unpaid, number needing review)
that opens Operations. The amount still to collect is never part of the treasury total.

## Assumed, to confirm

We build on these now so work is not blocked. Each one is configurable: if AIESEC answers
differently, we change settings, not code. Status of all six: **Assumed, to confirm (2026-11-05)**.
Question numbers refer to section 5 of `docs/status-report.md`.

### A1. National Committee posting accounts and instalments (answers Q1 below; report Q7)
**Assumption:** the fixed monthly payment posts to "LC | Entity Affiliation Fee Costs: Fixed Payment".
Each APD/realization component posts to the matching royalty account ("LC | Entity Affiliation Fee
Costs: oGV Royalty", … "iGTe Royalty"). A payable can be paid in one or more payments, never more
than the amount due.
**Why:** unblocks the NC calculator and payment workflow (§8; §18 rows 22-27).
**Configurable via:** a product → Chart of Accounts mapping table, editable by VP Finance only, audited.
**Status:** Assumed, to confirm.

### A2. Exchange participant revenue account (report Q8)
**Assumption:** a participant payment is income on that product's fee account: "Partner Fee" for
incoming products (iGV, iGTa, iGTe), "Program Fee" for outgoing products (oGV, oGTa, oGTe).
**Why:** unblocks exchange payments in manual mode (§7.3; §18 rows 28-29).
**Configurable via:** the same product → account mapping table as A1 (VP Finance only, audited).
**Status:** Assumed, to confirm.

### A3. Participant fees for iGV and outgoing products (report Q4)
**Assumption:** no default value. Until VP Finance sets a fee, a new obligation for these products is
created with its expected amount "to be set" and flagged for review. The fee is never inferred from
National Committee rates (spec §7.2, §19).
**Why:** lets the exchange module ship before the fees are known (§7.2; §18 row 21).
**Configurable via:** a fee table by product + duration with an effective-from date, seeded with
iGTa/iGTe Short 250, Mid 320, Long 350 TND; VP Finance only, audited.
**Status:** Assumed, to confirm.

### A4. Flat 35 TND National Committee rate for iGTa and iGTe (report Q5)
**Assumption:** 35 TND per realization for both iGTa and iGTe, for every duration (the spec §19
current rule).
**Why:** unblocks the incoming NC component (§8.3; §18 row 22; Appendix B).
**Configurable via:** an NC rate table by product (and optional duration) with an effective-from
date, seeded with all §8.1–8.3 values; VP Finance only, audited.
**Status:** Assumed, to confirm.

### A5. Event scenario unit (report Q10)
**Assumption:** the scenario unit is one delegation, as written in spec §11.
**Why:** unblocks the event scenario calculator (§11; §18 row 31).
**Configurable via:** a unit label stored on each event scenario (default "delegation"); the
formulas do not change.
**Status:** Assumed, to confirm.

### A6. Exchange data from an EXPA CSV export until API access (answers Q3 below; report Q1-Q3)
**Assumption:** until EXPA API access is granted, approvals (APD) and realizations are imported from
an EXPA CSV export. The import uses the same idempotent logic as the future API sync, keyed on the
stable external participant ID: importing the same file again never duplicates an obligation, never
erases payment history and never marks anything as paid. Switching to the API later changes only the
data source.
**Why:** unblocks amount-due records (§7.1) and the APD/realization counts for the NC calculation
(§8.4); §18 rows 19-20.
**Configurable via:** a data-source setting (CSV import now, API later) that feeds one shared sync service.
**Status:** Assumed, to confirm.

### A7. Settled / unsettled status of a person's history row (spec §5.1)
**Assumption:** each history row carries a `settlement` status computed by the backend:
a personal-funds expense uses its own reimbursement status (Settled / Partly settled / Unsettled);
rows that feed member-held funds (collected income, spending from held funds, handovers), an advance
(advance, spending from it, return) or a loan stay Unsettled while that balance is non-zero for the
person, and become Settled when it is back to zero; plain payer / payee rows are Settled when they post.
**Why:** §5.1 asks for settled and unsettled items in the history; held funds and advances are pooled
balances, so there is no per-row matching to rely on.
**Status:** Assumed, to confirm.

### A8. "Owed by the person" on the profile (spec §5.1)
**Assumption:** the ledger has no separate receivable from a person: what a person owes the LC is the
LC money they hold (pending handover) plus their outstanding advance. The profile shows these as two
labeled cards under "Owed to the LC", and the amounts the LC owes them (personal expenses to reimburse,
loans to repay) as separate cards under "Owed by the LC". The two sides are never netted. Zero cards are
hidden; when all are zero the profile shows "All settled".
**Why:** §5.1 "show amounts owed by the person and owed to the person separately".
**Status:** Assumed, to confirm.

### A9. "Draft and Pending older than 7 days" on the dashboard (spec §14.1)
**Assumption:** a Draft or Pending transaction needs attention when its own transaction date is more
than 7 days before today (Tunis time), i.e. dated on or before today − 8 days. The transaction date is
used rather than the creation time, so the dashboard count and the filtered transaction list it opens
(status Draft + Pending, dates up to that day) always show the same items.
**Why:** §14.1 asks for an attention list; the threshold is not in the spec (it came with the task).
**Status:** Assumed, to confirm.

### A10. Dashboard scope until the planning modules exist (spec §14.1)
**Assumption:** the dashboard shows actuals only: treasury balances, member-held funds and amounts owed
to members (separate card, never in the treasury total), and income / expenses / net for the current
month with a 6-month net trend (each month's figures come from the same P&L calculation as the report).
Exchange collections, National Committee, semester budget, event scenarios and cash-flow forecast show
as "Coming soon" tiles with no numbers. "Income" on the dashboard is net revenue (gross − refunds/discounts).
**Why:** those modules are not built yet; showing invented numbers would mislead.
**Status:** Assumed, to confirm.

### A11–A19. Defaults for the VP's exchange and receipt questions (assumed 2026-11-07)
These answer gap-analysis questions (GA-Qn in `docs/gap-analysis-2026-11-07.md` §7). **Status: Assumed, to confirm.**
- **A11 (GA-Q2) Partial payments:** allowed; the total paid can never be above the amount due.
- **A12 (GA-Q3) Payment date:** entered by Finance, default today.
- **A13 (GA-Q4) Contract status:** the Yes/No field is kept, optional.
- **A14 (GA-Q7) "Paid by member":** always the member's own money (`PERSONAL_FUNDS`, so the LC owes them).
- **A15 (GA-Q10) No Petty Cash in deposit/withdrawal:** this is intended. Transfers still move cash to and from Petty Cash (V4).
- **A16 (GA-Q11) Theme:** an original board-game theme (no Monopoly/Hasbro elements), optional, not the default.
- **A17 (GA-Q12) Receipts:** JPG, PNG or PDF, at most 10 MB per file.
- **A18 (GA-Q13) Sync:** hourly; "Sync now" for VP_FINANCE only.
- **A19 (GA-Q15) Participants:** linked to People as Other Persons.

### A20–A24. GIS sync details (assumed 2026-11-07, phases P5/P6)
**Status: Assumed, to confirm.**
- **A20 Status regression:** GIS statuses are ranked open < applied < accepted < approved < realized < finished < completed.
  Withdrawn, rejected, declined and "broken" statuses count as going backwards. When a known participant goes
  backwards, the sync updates its GIS fields, sets `needsReview` (reason `STATUS_REGRESSED`), and never changes its
  amount due or payments. Unknown status names are stored as they are and never flagged as a regression.
- **A21 Unknown GIS values:** a programme other than GTa/GTe/GV, or a duration other than short/mid/long, is kept with
  an empty category or duration and flagged (`UNKNOWN_PROGRAMME` / `UNKNOWN_DURATION`). Nothing is guessed.
- **A22 Fee reference date:** the fee in force on the approval date (OGX) or the realization date (ICX) sets the amount
  due. The amount is fixed when the participant is first synced; a later fee change never re-prices it.
- **A23 Query form:** the client sends the LC id, dates and page as GraphQL variables. If the API refuses variables,
  it switches once to the same query with the values written in. Only whole numbers and exact `YYYY-MM-DD` dates are
  ever written in. `npm run exchange:sync:dry` prints which form the API accepted.
  **Observed 2026-11-08:** the real API refused variables, so the sync uses the literal form.
- **A24 Date window:** GIS is queried by Tunis calendar dates. The end of the range is tomorrow, so today's
  applications are always included. The watermark (max date observed) only advances after a fully successful run.
- **A25 Duration "medium":** the real API sends `duration_type = "medium"` (7 OGX applications in 2026), not "mid"
  as VP §6 says. It is mapped to Mid-term. Dry run 2026-11-08 found no null or empty durations.
- **A26 Exchange payments (P7):** both roles record and reverse payments (like transactions). Only VP Finance sets or
  corrects the amount due, always with a reason, never below what was already paid; setting it never posts.
  A payment is refused while the amount due is "to be set". A reversal that would make a member's held funds or a
  location negative (e.g. the cash was already handed over) is refused: reverse the handover first.

### A27–A29. Run-only test setup for the VP (decided by the maintainer 2026-11-10)
Tooling only, no change to the accounting rules. See `CONTRIBUTING.md`.
- **A27 Docker run mode:** the API also runs as a container (`api` service, compose profile `app`). On start it
  applies migrations, seeds the Chart of Accounts, then serves on `0.0.0.0:3000`. It is a TEST setup on the VP's own
  computer (no backup, plain HTTP on the LAN), not the production deployment.
- **A28 First VP account:** when the users table is empty, the container creates one `VP_FINANCE` user from
  `FIRST_VP_EMAIL` / `FIRST_VP_NAME` / `FIRST_VP_PASSWORD` (min 12 chars, example value refused), with a `SYSTEM`
  `user.created` audit row, like `npm run user:create`. `SEED_DEMO=true` also loads the demo data (refused in production).
- **A29 Server address on the phone:** debug builds only. The login screen can save a backend address that overrides
  `--dart-define=API_BASE_URL`. Release builds ignore it and still require the build-time URL.

## Open questions

### Q1. National Committee payments
Which specific accounts do per-product royalties and fixed payments post to, and can they be paid in installments?
→ Working assumption: see A1.

### Q2. "Related event" (spec §4.3)
What is an event? The field is not implemented until this is defined.

### Q3. Exchange API access (spec §19)
Which provider and authentication (EXPA), the stable participant ID, and the exact field names for APD,
realization, product and duration?
→ **Answered by V6** (GIS GraphQL API, Application ID).

### Q4 (GA-Q1). Amount due per category and duration
Only iGTa/iGTe are known (250 / 320 / 350). What about iGV, oGV, oGTa and oGTe? (see A3)

### Q5 (GA-Q5). Cancelled, withdrawn or rejected applications
After APD or realization, does the obligation stay, become zero, or get flagged? What about money already paid (refund through D1)?

### Q6 (GA-Q6). Exchange payments in the Transactions list
Should they appear there (read-only), or only in Operations and the P&L? (V5 assumes read-only rows.)

### Q7 (GA-Q8). Closing hidden features
How should open reconciliations ("Under investigation") be closed now that Reconcile is hidden (V2)?
How is a Petty Cash theft or shortage recorded now? (Existing advances can still be returned, V3.)

### Q8 (GA-Q9). Withdrawal reasons
What exact list of simplified withdrawal reasons? (Blocks phase P3.)

### Q9 (GA-Q14). ICX participants without a Bardo payment
Do ICX participants who paid another entity still get an obligation?

### Q10 (spec §19). Receipt retention
How long must receipts and proof files be kept, and may they ever be deleted once the record is Done?
Until answered (P4, 2026-11-08): **nothing is deleted automatically**. A file can only be removed by a
user while its transaction is Draft or Pending; on Done records and exchange payments proof is add-only.
Types and size are settled by A17 (JPG, PNG, PDF; at most 10 MB).
