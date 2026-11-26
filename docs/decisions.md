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

### V8. Default amounts due (decided 2026-11-13) — overrides spec §7.2 for iGTa/iGTe
| Product | Short | Mid | Long |
|---|---|---|---|
| oGV | 200 | 200 | 200 |
| oGTa, oGTe | 230 | 250 | 280 |
| iGTa, iGTe | 250 | 280 | 320 |
| iGV | no default: "to be set" by VP Finance (not stable) | | |

Every amount due stays correctable per participant (VP Finance, with a reason, A26). Seeded effective from
2026-01-01 (`backend/src/exchange/fee-lookup.ts`). This answers Q4. **Conflict:** spec §7.2 and §18 row 21 say
iGTa/iGTe Mid 320 and Long 350. The VP wins; row 21's test now checks 250 / 280 / 320 and says so. A database
already seeded with the old values gets the new ones only for rates no participant was priced with (A22: an amount
due is never re-priced). Each sync also prices participants still "to be set" once a fee applies (A32), so the
oGV/oGT participants synced before V8 get their amount at the next sync.

### V9. Exchange payment: amount, date, method, optional description (decided 2026-11-13)
Recording a payment asks no reason. Bank 1 / Bank 2 mean a bank transfer (virement); Cash may name who collected
it (V1, R10). An optional free-text description (max 500) is kept with the payment and shown in its history.

### V10. Contract holder (decided 2026-11-13)
When "Contract signed" is Yes, the app asks who keeps the contract: any active person from People, optional.
"No" (or clearing the answer) removes the holder; the database refuses a holder on an unsigned contract. Both
roles may set it, audited, never posts. (Assumed: any person, LC member or other; to confirm.)

### V11. Operations works by month, with GV / GT tabs (decided 2026-11-13)
The Operations list opens on this month. A month bar steps month by month (never past this month) and the filters
sheet offers This month / Last month / All months. A participant belongs to the Tunis month of its approval (OGX)
or realization (ICX). Inside OGX / ICX, tabs GV / GT; the GT list shows oGTa then oGTe (iGTa then iGTe) under
separators. An "Other" tab appears only while GIS sent an unknown programme.

### V12. Transactions statistics (decided 2026-11-13)
Day and period totals also count exchange payments (not reversed) when the list shows them (`includeExchange`,
same rule as the read-only rows). Pending reminders appear on their own line, "not counted yet", never in the totals.

### V13. Operations loads the chosen month from GIS (decided 2026-11-13)
Picking an earlier month asks the server to fetch that month from GIS (`POST /exchange/sync {month}`), both finance
roles and viewers; the watermark never moves back; a month loaded in the last 10 minutes is not fetched again.

### V14. Simple treasury operations (decided 2026-11-13)
Transfer = Bank 1 <-> Bank 2 only. Deposit = cash from Petty Cash into a bank; Withdrawal = cash from a bank into
Petty Cash; just bank, amount, date, description (flags `cashDepositWithdrawal` on, `pettyCashTransfers` off; the
spec natures stay in the backend). No P&L effect; a negative balance is refused. Reimburse accepts one "amount paid
now" split oldest first. `GET /treasury/movements` + the Activity screen list every operation with who did it.
This answers Q8 (withdrawal reasons: none).

### V15. Three roles (decided 2026-11-13) — changes the "exactly two roles" rule
VP Finance (everything), Finance Manager, Viewer (read-only: every write refused by RolesGuard, buttons hidden).
VP Finance manages accounts in Profile → Users (add with a first password, change role, turn access off). The
Finance Manager's money actions wait for VP Finance (V17).

### V16. Dropped: event scenario calculator and cash-flow forecast (decided 2026-11-13)
Spec §11 and §13 are not built. Their §18 rows (7 "Pending reminder not in forecast", 31 "Event scenario") stay
as `it.todo` marked "dropped by VP decision V16". Roadmap order agreed the same day (`docs/BACKLOG.md`):
users and approvals, automatic refresh; then National Committee payments; P&L rework with the semester budget;
To-Do list; notifications (budget advice, NC payment due, To-Do reminders); CSV export; UI/UX pass and the theme.

### V17. Finance Manager changes wait for VP Finance (decided 2026-11-13)
What a Finance Manager does that moves money is sent to VP Finance as an approval request instead of being applied:
marking a transaction Done (it stays Draft meanwhile), reversing a transaction, every treasury operation and its
reversal, recording or reversing an exchange payment, and the contract answer. VP Finance approves (it is then
applied, posted once, audited with both names) or rejects with a note. Drafts and Pending reminders, people and
receipts are not money and stay direct. (Assumed: people and receipts direct; to confirm.)

### V18. National Committee payments in Operations (decided 2026-11-13)
Operations → National Committee (the bank icon in the app bar, or the Home card) shows one row per month of the
year: amount due, paid, left, status (Not calculated / Not paid / Paid in part / Paid / Late) and the payment dates.
A month = 798.180 fixed + spec §8.2 rate per APD approved that month (Tunis time) + §8.3 rate per realization
realized that month, counted from the synced GIS participants. "Calculate" stores the counts and rates (never
posts); paying an uncalculated month calculates it first. A payment can be partial, on any later date ("we pay it
next month"), from Bank 1, Bank 2 or Petty Cash, with an optional description; it posts once (Dr Fixed Payment /
Royalty accounts, the fixed part first, Cr the location, A1) and never exceeds what is left. The "pay by" date
(default: the last day of the next month) can be moved by both finance roles. A Finance Manager's payment or
reversal waits for VP Finance (V17). Only calculated months can be "Late" (older months may have been paid before
the app). A recalculation that would go below what was paid is refused. NC payments are not rows in the
Transactions list (they are in the P&L and the treasury history); see Q11.

### V19. To-Do list (decided 2026-11-13)
Home → To-Do: title, optional details, due date, priority, status (To do / In progress / Done), an optional expected
amount and an optional person ("collect 250 TND from Sami"). Grouped Late / Today / Coming up / No date; done items
are hidden behind a button. Ticking an item done never records money (spec §12, §18 row 32). Both finance roles
write directly (not money, no approval); only VP Finance gives an item to someone else; only VP Finance or the writer
deletes it. Every write is audited. (Assumed A35: the optional person field, not in spec §12.)

### V20. Notifications in the app (decided 2026-11-13)
A bell on Home lists what needs attention, most urgent first; tapping one opens the right screen. Computed by the
server from the live data each time (nothing stored, nothing changed): changes waiting for VP Finance (VP), the
Finance Manager's requests decided in the last 7 days, National Committee month late or due within 7 days, To-Do
items late / today / tomorrow (for the person responsible), exchange amounts unpaid 30 days after APD/realization,
part payments, contracts without an answer (last 90 days), member-held money and open advances, drafts and pending
reminders older than 7 days. Budget advice waits for the semester budget (B2). Phone push notifications are not
built yet: see Q12.

### V21. Statistics (decided 2026-11-13)
Home → Statistics, for the last 3, 6 or 12 months: income and expenses by month (chart), monthly averages, best and
weakest month, APDs and realizations by month, top 5 expense and income accounts with their share, exchange money
collected per product (collected / due, %), and the National Committee year (due, paid, left). Read-only.

### V22. Re-approved OGX participants, and Home quick actions (decided 2026-11-13)
On an OGX participant who paid nothing, "Re-approved exchange participant" marks a re-approval (APD again after a
break): the participant owes nothing (shown and counted as 0, status "Re-approved") and the APD is **never** counted
in the National Committee amount. The participant screen then asks "Reported to the National Committee?" (Yes/No);
while the answer is No, a warning notification stays in the bell and opens the participant. "Undo re-approved" puts
everything back. Both finance roles; a Finance Manager's answer waits for VP Finance (V17). Never posts, audited.
Refused for ICX participants and for a participant with a payment (reverse it first). The stored amount due is kept
unchanged so Undo restores it.
The National Committee amount counts every APD (OGX) and realization (ICX) of the month from GIS, whether or not the
participant paid the LC (spec §8.2–8.3); only re-approved participants are left out.
Home: the "Coming soon" row is removed (§11/§13 dropped by V16, the NC module is built, the budget comes with B2).
Quick actions: New transaction, Transfer, Pay NC, Add To-Do, Operations, Statistics.

### V23. Lucky7: new name, logo and board-game theme (decided 2026-11-13)
The app is called **Lucky7** (launcher label, splash, login, Home). Its logo is the "Lucky 7" badge sent by the
VP (`mobile/assets/brand/lucky7_logo.png`, also the Android launcher and splash icon). The board-game theme replaces
the blue theme everywhere (light and dark): paper-cream board, game red, ink-outlined "board tile" cards and buttons
with a hard shadow that press down, Lato Black headings with a dashed "route" under section titles, a red banner
hero card with a halftone, a hopping navigation icon, cards "dealt" into lists, rolling dice while loading and a
coin burst on success (all off with reduce motion). Every colour pair passes WCAG AA (contrast test).
**Local use only:** the badge shows a character that belongs to a board-game brand (Hasbro). The VP confirmed the
app is for the LC's own use, not the Play Store or App Store. Before any public release the logo must be replaced
by an original one, and no brand name may appear in the app (this supersedes A16 for the local build only).
The business logic did not change.

### V24. DM, phone notifications, data export, P&L drill-down, plain wording (decided 2026-11-13)
- **DM:** every screen, button and notification says "DM" where it said "National Committee" / "NC" ("Pay DM",
  "DM payments", "Reported to the DM?"). Code names and the Chart of Accounts entry are unchanged.
- **Phone notifications (answers Q12):** local notifications, no Firebase. The alerts and warnings of the bell also pop
  up on the phone and stay in its notification shade, even with the app closed: the app checks when it is open and
  about every 15 minutes in the background (Android WorkManager, only with a network). Each one is shown once while
  it lasts; info items stay in the bell. Tapping opens the same screen as in the bell. Permission is asked once after
  sign-in; signing out stops the checks and clears them.
- **Export data:** Profile → Export data (every role, read-only, each export audited as `data.exported`). Choose a
  period (this/last month, this/last year, or dates; at most 3 years), everything or chosen sections, and filters
  (type, status, bank or cash, OGX/ICX, account, person). The server builds one Excel file: Summary, Transactions,
  Journal, P&L, Treasury, People, Exchange, Exchange payments, DM months, DM payments, To-Do, Accounts. The phone's
  share sheet opens with the file attached: pick Gmail or any mail app and the recipient.
- **P&L:** tapping a section title (Revenue, Direct costs, Overhead…) lists every record of every account in it for
  the period, each line naming its account. A "Bank and cash on <last day>" card shows Bank 1, Bank 2, Petty Cash and
  the total at the end of the period, beside the P&L and never inside it.
- **Wording:** no bracketed asides or accounting jargon in the app ("With members", not "With members (not in the
  total)"; "Description", not "Description (optional)").

### V25. Terms and the semester budget (decided 2026-11-14)
- **Terms:** the AIESEC year runs from 1 February to 31 January ("2026.27"). Each term is reported on its own (P&L
  period "Term", export "This term", budgets), while banks, cash, people and accounts simply carry on.
- **One budget per semester** (spec §10): a planned TND amount per P&L account and per month, imported from the AIESEC
  budget template as Excel (.xlsx) or a PDF of the same table, checked in a preview, then saved. Importing again
  replaces it. Any amount can be changed in the app; every change keeps old value, new value, who, when and an
  optional reason. Both finance roles import and edit (a budget is not money: no approval); viewers read it.
  A budget never posts.
- **Budget vs actual:** actual amounts come from the P&L (Done records only). "Planned so far" = past months fully +
  this month up to today. Per account and in total: planned, so far, actual, gap, execution %, month by month.
- **Advice** (also notifications, alerts and warnings only): over budget, close to the limit (90%), spending faster
  than planned (15% above the plan so far), spent with no budget, revenue behind plan (under 80% of the plan so far),
  target reached, "good job: costs under control", "revenue on track", and "beware: heading for a deficit" (the
  result so far plus what is still planned). Home shows the current budget at a glance.
- **Month filter (2026-11-14):** the budget shows the whole semester or one month of it (the plan, actuals, statuses
  and advice of that month only, e.g. iGV Accommodation for February alone). The months add up to the semester.
- **Term and semester pickers:** any term (no limit), Semester 1 (February–July start) or Semester 2. From a budget,
  "Open the P&L for this semester" and, per account, "See the records in the P&L" show the same dates; a test checks
  that the budget's actuals equal the P&L. Statistics are built on the same P&L (tested month by month).

### V26. Quick unlock with Face ID / fingerprint / passcode; Lucky7 on the iPhone home screen (decided 2026-11-14)
- **Stay signed in:** unchanged. The refresh token (30 days, `REFRESH_TOKEN_TTL_DAYS`) is renewed on every use, so
  the password is needed again only after 30 days without opening the app, or after "Sign out".
- **Quick unlock (iOS and Android):** optional, per phone, off by default. When on, the app opens on an unlock
  screen and the system prompt asks for Face ID / Touch ID / fingerprint, falling back to the phone passcode.
  It only unlocks the session already stored on the phone; the password is never stored and the server login is
  unchanged. "Use email and password" signs out (refresh token revoked) and goes to the normal login.
- **Turning it on:** asked once per phone after the first password login ("Turn on quick unlock?"), and a switch in
  Profile. Turning it on needs one passed check; turning it off needs none. Hidden when the phone has no
  biometrics and no passcode.
- **Scope:** the lock is asked when the app starts (cold start), not each time it comes back from the background.
- **Android:** `MainActivity` is a `FlutterFragmentActivity` (needed by the fingerprint prompt). The launch theme
  is unchanged; `local_auth` asks for an AppCompat launch theme only on Android 8 and below.
- **iOS home screen:** the app is named **Lucky7** and its icon is the Lucky7 badge (V23) on white, like Android.
  The same V23 limit applies: local use only, the logo must be replaced before any public release.

### V27. Online hosting on free plans: Render + Neon (decided 2026-11-14)
- The backend runs as the existing Docker image on a **Render** free web service; the database is a
  **Neon** free PostgreSQL project (Frankfurt) and receipts go to a private **Neon Object Storage** bucket.
  Render's own free PostgreSQL is not used (it is deleted after 30 days).
- Accepted free-plan limits: the server sleeps after 15 minutes without requests (~50 s wake-up, the hourly
  GIS sync only runs while awake) and Neon keeps a 6-hour restore window, so weekly manual backups are part
  of the routine.
- The code is deployed from the maintainer's own repository (`AhmeedGhoul/lucky7`, `main`); the original
  repository stays the upstream. No code change was needed.
- Steps, backups, restore and troubleshooting: `docs/DEPLOYMENT.md`.

### V28. Wait for the sleeping server at start-up (decided 2026-11-14)
Because the free server sleeps (V27), the app's first screen asks `GET /health` every 3 seconds for up to
90 seconds before using the stored session. After 2 seconds without an answer it shows "Waking up the
server…" with a short explanation; after 90 seconds it shows "Can't reach the server" with **Try again**
and **Continue anyway** (which goes on to the normal start: quick unlock, login or Home). Normal API calls
keep their 10–20 s timeouts.

### V29. Offline-first app: data kept on the phone, changes sent through an outbox (decided 2026-11-15)
Replaces the start-up wait of V28: the app never waits for the server to show data or accept a change.
- **Reading:** the phone keeps a copy of the data it has loaded (a local database). Screens show that copy at
  once and refresh it in the background; an "Offline" or "Server waking up" banner says when the copy may be
  old. Signing out clears the copy.
- **Writing offline:** transactions (create, edit, status change, reversal request), treasury movements, to-dos,
  approval decisions and receipt uploads are saved on the phone first, in an outbox, and sent in order as soon
  as the server answers. Users, export, GIS sync and settings stay online-only.
- **Pending badge:** a change not yet accepted is shown with "Waiting to sync". Balances, totals and the P&L
  stay the server's: they never include a waiting change, and a note above them says how many changes are not
  counted yet (decided 2026-11-15 instead of "estimated" totals: the phone never computes money, so nothing can
  be counted twice). A Done record waiting on the phone is drawn like a draft and cannot be reversed until the
  server has posted it. The ledger is still written only by the server, inside one database transaction, when it
  accepts a Done record; the phone never posts anything.
- **Refused changes:** if the server refuses a change (role, validation, budget rule), the phone keeps it and
  shows why, so it can be fixed and sent again, or discarded.
- **Never twice:** every queued change carries a unique key (`Idempotency-Key`). The server stores the key with
  its answer, so a change sent again after a lost connection is answered from the stored result and is never
  saved, posted or audited twice.
- **Conflicts — the server wins, the user reviews:** an edit carries the version it was based on. If the record
  changed on the server in the meantime, the server refuses it (409) and the phone shows both versions; the
  user chooses to keep the server version or re-apply theirs.
- **Order and chains:** changes are sent one at a time, oldest first. A refused or conflicting change
  holds back later changes to the same record until the user decides; other records keep going. A record
  created offline gets its server id when accepted, and later offline edits of it are sent with that id and
  with the version the server gave the previous change (so a chain of offline edits is not a conflict).
- **On the phone:** a save waits up to 4 seconds for the server; refused within that time, the form shows
  the server's message as before. Otherwise the change shows at once with "Waiting to sync", a bar above the
  tabs counts waiting changes and those needing a decision, and "Changes on this phone" (Profile) lists them
  with Send again / Discard / Apply mine again / Keep their version. Sign-out warns when changes are unsent
  and deletes them; an expired session keeps them for the same user.
- **Rollout:** To-Dos (step 3); transactions — create, edit, Mark as Done, reversal — and treasury operations
  and their reversals (step 4); approval decisions (approve, reject, cancel) and background sending (step 5);
  receipts (step 6).
- **Receipts:** while the server answers, a receipt uploads live with its progress bar, as before. Offline, when
  the connection drops during an upload, or on a record only on this phone, the picked file (already checked:
  JPG, PNG or PDF, at most 10 MB) is kept in the app's private folder and queued; it is sent as the same upload,
  after its record, and its file is deleted once sent, discarded, or at sign-out. A receipt the server refuses
  stays on "Changes on this phone" with the reason. A transaction created offline opens from the phone;
  its receipts are added from its page once the server has it.
- **Background sending:** Android sends the outbox with WorkManager as soon as the phone has a network, even
  with the app closed or after a restart, retrying with a growing pause; the 15-minute notification check sends
  it too. iOS does not allow apps to keep running: when the app is left with changes waiting it uses the extra
  time iOS gives (about 30 s), and iOS background refresh (`lucky7.outboxRefresh`) sends more when iOS allows it
  (not after the app was swiped away); otherwise the outbox is sent the next time the app opens. The background
  task sends only the changes of the user signed in on the phone (the outbox owner, cleared at sign-out), with
  their stored session; if it and the open app send the same change, its Idempotency-Key makes the server save
  it once. After a server error (5xx, rate limit) the outbox pauses until its retry instead of retrying each new
  change. Queued changes are never lost.

### V30. Open at once after Face ID / passcode; Live badge on Home (decided 2026-11-15)
- **No wait after unlocking:** the phone keeps who is signed in (id, name, email, role — never the password)
  in the Keychain / Android Keystore next to the session tokens. After Face ID / passcode (or at start-up
  without quick unlock) the app opens at once as that user, from the data saved on the phone; the server is
  asked in the background. Its answer replaces the stored user (a changed role applies); a refused session
  signs out like an expired one; no answer (offline, server asleep) changes nothing. Sign-out and an expired
  session remove the stored user. Only the first start after installing (or after an update from 1.1.0, once)
  still waits, and then the unlock screen says "Waking up the server…" instead of spinning silently.
- **Not stored:** the email and password. Signing in with them still needs the server (first login on a
  phone, after sign-out, or after 30 days without opening the app).
- **Live badge:** next to the Home title, Live (green), Waking up (blue, spinning) or Offline (amber). It
  follows every request and the phone's network changes, and while online asks `GET /health` every minute,
  so it never shows Live for a server that fell asleep. Tap to check again.

### V31. Offline edit conflicts: reported, seen by VP Finance, decided by rule (decided 2026-11-15)
- **What a conflict is:** an edit (transaction or To-Do) made offline that reaches the server after someone saved
  a newer version (409 STALE_VERSION). The newer version always stays until a decision is made. The 409 now says
  who saved it and when (from the audit log).
- **Reported to the server:** the phone that made the change reports it (`POST /sync-conflicts`, once per attempt).
  **VP Finance sees every open conflict; everyone else sees only their own** (`GET /sync-conflicts`; someone
  else's is "not found").
- **Who decides:** the owner may always keep the newer version. Applying the offline change is allowed to the
  owner only when the newer version was theirs too (their other phone); **over someone else's change — e.g. one
  Finance Manager's offline edit against another's — VP Finance decides**. VP Finance may decide either way on any
  conflict. A conflict is decided once (a second decision is refused).
- **Carried out by the owner's phone:** the decision is stored on the server; the record is never changed by the
  conflict itself. The owner's phone checks every minute while a conflict waits (and whenever it syncs, also in
  the background) and then drops its change (keep) or sends it again on the latest version (apply), as the owner,
  with their role and audit trail. If that clashes again, it is a new conflict.
- **Where it shows:** a "Conflicts" entry in Profile (VP Finance: everyone's; others: their own) with Waiting /
  Decided; a red dot on the avatar on Home when a change or a conflict waits for a decision; a notification for
  VP Finance ("… wait for your decision") and for the owner; and, when the background task finds a refusal or a
  conflict while the app is closed, a phone notification. "Changes on this phone" stays in Profile even when
  empty ("Everything is saved on the server").
- **Unlock without the server:** if the phone has nothing saved to open with yet and the server can't be reached,
  the app stays on the unlock screen with a note (the session is kept) instead of going to the login.

### V32. Test the backend on Google Cloud Run (decided 2026-11-15)
- A second copy of the backend runs on Google Cloud Run (`europe-west1`, next to the Neon database), on a free trial
  with a $5 budget alert. The v1.2.1 apps use it; Render keeps running on the same database during the test.
- It sleeps when unused (0 instances, to stay inside the free allowance) and wakes in about 9 s (Render: about 50 s).
  To wake fast its image (`Dockerfile.cloudrun`) has production libraries only and Node's compile cache, the Excel
  library loads only when a file is exported or imported, and it runs no start-up tasks: migrations, seed and the
  first account stay with the Render deploy (or `docker-entrypoint.sh tasks`). `STARTUP_TASKS=skip` does the same
  with the normal image.
- Secrets are in Google Secret Manager, never in the image; `.gcloudignore` keeps `.env` files on the Mac.
- The hourly GIS sync is off on Cloud Run while Render runs, so two servers never sync the same data at once.

### V33. Deleting transactions (decided 2026-11-15)
- **Draft / Pending** (nothing posted): both finance roles may delete, after a confirmation. **Done or reversed:
  VP Finance only, with a reason.** Viewers never.
- Deleting a Done transaction keeps the books right: it is **reversed first** (a balanced reversal entry), so balances
  and the P&L are exactly as if it never existed; then the record is removed from every list. The journal keeps both
  entries (posted rows are never erased, so the ledger rule still holds) and the audit log keeps a copy of the deleted
  record, who deleted it and why.
- Refused while money depends on it: a reimbursement of that expense, a treasury movement linked to it, or a
  correction. Its waiting approval requests are cancelled. Its receipts are removed (rows and files) — this answers Q10
  for this one case only: a receipt of a Done record disappears only when VP Finance deletes the record.
- Offline it goes through the outbox like any change; a record that never reached the server is simply forgotten.
- **VP Finance has full access** to every transaction, whoever made it: edit any field (dates included) and set any
  status on Draft / Pending ones, mark Done, reverse, delete, and **correct a Done one**. A correction keeps the
  accounting rule: in one database transaction the Done record is reversed (with the reason) and the corrected record
  is posted, linked to it (`correctsEventId`); balances and the P&L show only the corrected figures, the journal and
  audit log keep both. Finance Managers keep their V17 limits.
- **VP Finance acting directly settles a manager's waiting request** on that record: marking it Done answers a
  "Mark Done" request (approved by them); another status change, a reversal, a correction or a delete cancels it. The
  VP's buttons are never hidden by a waiting request (a manager's are).
- **An approval the server can't apply** (it is applied as the manager would, money checks included — e.g. a bank with
  no money yet because no opening balance is set) stays waiting, and the app says why in a "Not applied" sheet.

### V34. One-off clean-up of the online database (decided 2026-11-15)
- Before real use, everything that varies is removed and the set-up kept, by `src/maintenance/clean-variable-data.ts`
  (dry run by default; `--yes` to delete, in one database transaction).
- **Kept:** users (their link to a person is cleared) and their sessions, Chart of Accounts, semesters, budgets and
  budget lines, exchange fee rates, the migration history.
- **Removed:** transactions, treasury movements (including opening balances: set them again), reconciliations,
  reimbursements, the journal, receipts (rows and files), exchange participants / collections / payments and the sync
  history and watermark (the next GIS sync starts from the beginning), National Committee payables and payments,
  To-Dos, approvals, conflicts, retry keys, budget change history, the audit log, and every person (LC members and
  others).
- The ledger, audit and exchange protection triggers are lifted only inside that transaction and restored before it
  commits. A backup is taken first (a Neon branch).

### V35. OGX forecast: participants accepted in GIS, not yet approved (decided 2026-11-17)
- **What:** OGX applications GIS shows as **accepted** (`statuses: ["accepted"]`, shown as `matched`, dated by
  `date_matched`). ICX is unchanged. Operations → OGX shows an "Accepted · forecast" card; its page lists them with
  This month (default) / Last month / Earlier / All, how many, how many this month, the expected fees and what was
  paid.
- **Always current:** GIS is asked when the page opens (reused within 2 minutes), on "Sync now" and with the hourly
  sync. Promoted ones leave the forecast for the main list; ones no longer accepted and never approved leave it too.
- **Linked, never typed twice:** an accepted application is stored on the **same participant row** (keyed by the GIS
  Application ID) that becomes the approved one. Its amount due is priced on the acceptance date. A payment or the
  contract recorded while accepted is the normal exchange payment / contract and is simply there once GIS approves it.
- **Never counted as approved:** the forecast (OGX with no approval date) is left out of the participants list, Home's
  owed figures, notifications, the National Committee, statistics and exports. A payment recorded on it is real money:
  it posts and appears in the treasury and the P&L like any exchange payment.
- **Left after paying:** no longer accepted, never approved, with a payment: shown apart on the page and flagged for
  review (`LEFT_ACCEPTED`): a refund to look at (D1). Accepted again later: back in the forecast.

### V36. Render suspended; migrations by a one-off Cloud Run job (decided 2026-11-17)
- Render is suspended: Google Cloud Run is the only server (V32), with the GIS sync on.
- Database migrations, the reference data and the first-account check run in the **`lucky7-migrate`** job (normal
  image, `docker-entrypoint.sh tasks`), once per update and before the service deploy (`docs/DEPLOYMENT.md` §12). The
  service itself still starts without them, to wake fast.

### V37. OGX forecast: GIS's three accepted steps, current month, by programme (decided 2026-11-17; replaces parts of V35)
- **Which applications:** the three steps the GIS website groups as accepted: **accepted by host** (`matched`: the EP
  has not accepted the offer yet, so "date EP accepted offer" is empty), **EP accepted the offer** (`accepted`) and
  **accepted by home** (`approved_ep_manager`, GT). V35 asked for `accepted` only and missed the other two (17 instead
  of 22 on 2026-11-17: 21 oGV and 1 oGTa).
- **Which date:** always **date marked accepted by host** (`date_matched`), the filter the team uses on the website.
- **Current month only** (Tunis time): the page shows the month accepted by host so far; Last month / Earlier / All are
  removed. A row of an earlier month that was never approved simply stops showing (it is not marked as "left").
- **Programme filter:** All / oGV / oGTa / oGTe, with a count on each, like Operations. The totals follow the filter.
- Each row says its GIS step. The step is stored as `gisStage` (GIS `status`).

### V38. The two banks are named UIB and Attijari (decided 2026-11-19)
- Bank 1 is **UIB**, Bank 2 is **Attijari**, everywhere the app and the server show a name: treasury, payment
  methods, transactions, approvals, exports, the P&L cash lines, and the Chart of Accounts ("LC | UIB",
  "LC | Attijari", renamed by migration `20261119100000_bank_names`).
- Only names change: the accounts keep their ids and system keys (`BANK_1`, `BANK_2`), so every journal line,
  balance and older record stays as it is. The codes in the API stay `BANK_1` / `BANK_2`.

### V39. Give money to a member, and spend it (decided 2026-11-24; reverses V3)
- The VP sometimes hands LC money to a member to pay for something. That is the spec's advance (§5.4), so the
  `advances` flag is back **on**, with plainer words: Treasury → **"Give to a member"** (Dr Member advances [m] /
  Cr location) and **"Member returns money"** (the unused part comes back). "Member hands over" is the old
  Handover (money a member collected comes into the LC).
- **Spending it:** a Done expense paid in Cash by a member who holds LC money given to them asks
  **"Whose money paid it?"**: *LC money given to them* (default; source `MEMBER_ADVANCE`, their balance goes down,
  the LC owes them nothing) or *Their own money* (`PERSONAL_FUNDS`, the LC owes it back: A14 unchanged).
- Nothing new in the ledger: no P&L effect when the money is given or returned; the expense counts once, when
  recorded. The overdraft guard (D3) still refuses spending more than they hold. §18 row 17 covers it.

### V40. A website next to the app, and new sign-in designs (decided 2026-11-24)
- **Website** (`web/`, React + TypeScript + Vite + Tailwind): every feature of the app on a big screen, on the
  **same backend and database** (no new endpoint, no second source of truth). Same rules as the app: VIEWER is
  read-only (buttons hidden, the server refuses writes), Finance Manager changes go to Approvals (V17), money is
  exact decimals end to end (decimal.js; charts use numbers for bar heights only).
- Not in the website: the phone-only offline outbox (V29) and Face ID / passcode unlock (V26). The site needs
  the server; offline conflicts made by phones can be decided on the Profile page (V31).
- Sign-in on the web: refresh token in localStorage ("Keep me signed in") or sessionStorage; the 15-minute
  access token is kept for the browser tab so a reload needs no refresh call (the server allows 10 per minute).
- **Hosting:** Cloudflare (Worker `lucky7-web`, free, `https://lucky7-web.lucky7-web.workers.dev`); a Cloud Run
  copy (`lucky7-web`, nginx) also exists. The API allows it through `CORS_ORIGINS` (`docs/DEPLOYMENT.md` §13).
- **Design:** the same board-game theme (paper board, game red, ink outlines, property-colour board edges), laid
  out for each screen: the app's login is a title-deed card between board edges; the website's login is a board
  with a red "GO" panel and property cards beside the deed card.

### V41. Final touches: zero payments, People, filters, reminders, credits (decided 2026-11-25)
- **Exchange payment of 0:** allowed (the participant paid nothing for now). It is recorded on the participant and
  posts nothing (no money moved; no journal entry); reversing it posts nothing either. Negative amounts are refused.
  Migration `20261125100000_exchange_zero_payment` relaxes the check to `amount >= 0`.
- **People:** "Other" no longer lists exchange participants that only came from GIS. A person shows once used in
  the books (transaction, treasury move) or a To-Do. LC members are unchanged. Participants stay in Operations.
- **Statements newest first:** `GET /treasury/locations/:location/movements?order=desc` (the apps and the website);
  each row still shows the balance right after it. Default stays oldest first for older apps.
- **Same date filters:** Operations accepts `dateFrom`/`dateTo` (on the approval / realization date) like
  Transactions. Website: one date filter (Today, This week, This month, Last month, a month, a custom range, All).
  App: Operations keeps its month bar and gains a custom range, like Transactions.
- **Phone reminders:** alerts and warnings still open pop up again about once a day (every 20 hours at most);
  iPhones also check in their background refresh.
- **Credits:** a credits page (app: Profile → Credits; website: Credits) for the Lucky7 department, Finance,
  AIESEC in Bardo, term 2026/27.
- **Website address:** `https://aiesec.luckyseven.tech` (Cloudflare).

### V42. A new term can start from new values (decided 2026-11-26)
- A term runs **1 February → 31 January** (V25). Banks, cash and every account still carry on from one term to the
  next; the P&L, budgets and statistics read one term at a time.
- **New term card** (VP Finance, Home and Treasury, app and website): for UIB, Attijari and Petty Cash, either
  **keep** the balance the books carry over, or **set a new starting value** (e.g. the real bank balance on
  1 February). Only the difference posts, as a `TERM_OPENING` movement dated the first day of the term, against
  opening balance equity: **never P&L**. One decision per location per term (`term_openings`, migration
  `20261126100000_term_openings`); reversing the movement in Treasury activity lets the VP decide again.
- Not offered in the term Lucky7 started in (nothing was in the books before it): the opening balances did that job.
- **Past terms stay readable:** "This term" / "Last term" in the dates of Transactions and Operations (website) and of
  Transactions (app), "Term" in the P&L (already), and term choices on the account statements (website).
- `GET /treasury/term`, `POST /treasury/term-openings` (VP only).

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
**Status:** Superseded by V8 (2026-11-13): defaults for every product except iGV.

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
- **A16 (GA-Q11) Theme:** an original board-game theme (no Monopoly/Hasbro elements), optional, not the default. → Replaced by V23 (Lucky7 is the only theme; local build only).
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

### A30–A33. GIS sync and Operations, audit against the VP's GIS document (assumed 2026-11-13)
Found while checking the code line by line against `docs/vp-feedback-2026-11-07.md` §1–10.
**Status: Assumed, to confirm.**
- **A30 Negative status on the first sync:** OGX rows are fetched because they were approved and ICX rows because
  they were realized. A row whose current GIS status is already negative (withdrawn, rejected, declined, broken)
  when it is first seen is a regression too: it is inserted with its amount due as usual and flagged
  `STATUS_REGRESSED`. Nothing is guessed away; what to do with it stays open (Q5).
- **A31 Fee date in Tunis:** the fee in force (A22) is picked by the Tunis calendar day of the GIS approval or
  realization timestamp, like every other date in the app. (Before: the UTC day, so a late-evening approval on
  31 December could get the old year's fee.)
- **A32 Late GIS data completes the amount-due record:** when a participant was first synced with an unknown
  programme or duration and a later sync brings it, the sync fills only what is still empty: the revenue account
  (A2) and, if a fee now applies, the amount due (priced as on a first sync, A22), then clears `FEE_TO_BE_SET`.
  A value already set (by the VP or an earlier sync) is never changed, so nothing is re-priced; payments can't
  exist yet because they need both values. Audited as `exchange_collection.completed_by_sync` (`API_SYNC`), never
  posts. "Needs review" is now always "at least one reason is left": it clears once GIS fixes the data.
- **A33 Operations linked to the P&L and the ledgers (VP §10):** ledger lines from an exchange payment carry the
  participant (`participantId`) in the P&L drill-down, a location's history and a person's statement, and open the
  participant in Operations. The participant screen shows every VP §9 field (Applicant ID, Opportunity ID,
  created date, slot start/end for OGX, slot start and experience end for ICX) and links to its revenue account
  in the P&L.

### A34–A35. National Committee rates and the To-Do person (assumed 2026-11-13)
**Status: Assumed, to confirm.**
- **A34 Rates in code:** the §8.1–8.3 rates live in `backend/src/national-committee/nc-rates.ts` with an
  effective-from date (2026-01-01). Each calculated month stores the rates it used, so a later change never alters
  a calculated month. A VP-editable rate table can replace the constant later without changing the stored months.
  An oGTa/oGTe participant without a duration, or a participant without a programme, is not counted and is shown
  as "could not be counted" on the month. Withdrawn/rejected participants are counted in the month of their APD or
  realization until Q5 is answered.
- **A35 To-Do person:** an optional person on a To-Do item, so "collect money from someone" can name them. Not in
  spec §12; informational only.

### A36. Money in the Excel export (assumed 2026-11-13)
**Status: Assumed, to confirm.** Amounts stay exact decimal strings everywhere in the app and the API. Only when the
export writes the Excel file are they turned into Excel numbers with 3 decimals ("#,##0.000"), so columns can be summed
in Excel. Excel itself stores numbers as doubles; nothing ever reads these numbers back into the app.

### A37. Semester dates from the budget file (assumed 2026-11-14)
**Status: Assumed, to confirm.** A budget file's months set its semester: starting February–July = "Semester 1",
otherwise "Semester 2", from the 1st of its first month to the last day of its last month (the template's first
semester runs February–August). Month names without a year belong to the chosen term (February–December = its first
year, January = the next). Thresholds (90%, 15%, 80%) live in `backend/src/budget/budget-report.ts`.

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
→ **Answered by V8** (2026-11-13). iGV has no default amount.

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

### Q11. National Committee payments in the Transactions list
Should NC payments also appear as read-only rows in Transactions (like exchange payments, V5)? Today they appear in
the National Committee table, the P&L (Affiliation fees) and the treasury history only.

### Q12. Phone push notifications → answered by V24 (local notifications, no Firebase)
Should reminders also arrive as phone notifications when the app is closed (To-Do due, NC payment due)? That needs
either local scheduled notifications (no server change) or a push service (Firebase), a choice for VP Finance.

### Q10 (spec §19). Receipt retention
How long must receipts and proof files be kept, and may they ever be deleted once the record is Done?
Until answered (P4, 2026-11-08): **nothing is deleted automatically**. A file can only be removed by a
user while its transaction is Draft or Pending; on Done records and exchange payments proof is add-only.
Types and size are settled by A17 (JPG, PNG, PDF; at most 10 MB).
