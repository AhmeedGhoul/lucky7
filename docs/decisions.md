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

## Open questions

### Q1. National Committee payments
Which specific accounts do per-product royalties and fixed payments post to, and can they be paid in installments?
→ Working assumption: see A1.

### Q2. "Related event" (spec §4.3)
What is an event? The field is not implemented until this is defined.

### Q3. Exchange API access (spec §19)
Which provider and authentication (EXPA), the stable participant ID, and the exact field names for APD,
realization, product and duration?
→ Working assumption: see A6.
