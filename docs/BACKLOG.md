# Backlog

The remaining work, written as issue-ready items. Each `## B<n>.` section becomes one GitHub issue:
the heading is the title, the **Labels** line gives its labels, and the rest is the body.
Sources: spec §8 and §10–14, [`status-report.md`](status-report.md), [`decisions.md`](decisions.md),
[`gap-analysis-2026-11-07.md`](gap-analysis-2026-11-07.md) and [`code-review.md`](code-review.md) §0 and §5.

Sizes: **S** ≤ 1 day, **M** 2–4 days, **L** 1–2 weeks. Every item follows the golden rules in
[`ONBOARDING.md`](ONBOARDING.md#2-golden-rules-never-break-these): planning modules never post to the ledger.

---

## B1. National Committee calculator and payables (spec §8)

**Labels:** `backend`, `mobile`, `ledger`, `spec` · **Size:** L

### Description
Calculate what the LC owes the National Committee for a period: a fixed 798.18 TND per applicable
month (generated once), plus a variable component per oGV/oGTa/oGTe APD and per iGV/iGTa/iGTe
realization at the spec rates. Store the calculation as a **payable**, which never posts. Record
payments against it, and each payment posts the expense once. Posting accounts follow assumption
A1 (fixed payment and per-product royalty accounts, as a VP-editable mapping).

### Acceptance criteria
- Counts come from synced exchange participants for the period. The UI shows counts × rates and subtotals.
- The spec §18 example gives 1,447.18 TND (798.18 + 134 + 260 + 150 + 105).
- No duplicate monthly fixed component, calculation or payment posting (unique constraints + e2e).
- Calculating creates no journal entry. A payment posts Dr royalty/fixed cost / Cr location, never more than the amount due.
- Payments can be reversed with a reason. Every write is audited and VP-only where the spec says so.
- §18 rows 22–27 move from `it.todo` to passing tests. New screens are in the responsive matrix.

### Files to look at
`backend/src/exchange/` (participants, `fee-lookup.ts`), `backend/src/ledger/ledger.service.ts`,
`backend/src/treasury/treasury-guard.ts`, `backend/prisma/schema.prisma`,
`backend/test/acceptance.e2e-spec.ts`, `docs/decisions.md` (A1, A4, Q1).

---

## B2. Semester budget (spec §10)

**Labels:** `backend`, `mobile`, `spec` · **Size:** L

### Description
One budget per semester: a planned TND amount for each budgetable revenue and expense account, compared
with actuals from the P&L for the semester's dates. Variance and execution %, with over-budget expenses
and under-plan revenue highlighted. Edits keep a history (old value, new value, editor, date).

### Acceptance criteria
- Only accounts flagged `isBudgetable` take an amount. Asset and control accounts are shown read-only.
- Actuals come only from journal lines (Done events). The budget never creates a transaction.
- Revenue variance = actual − planned. Expense variance = planned − actual. A planned amount of zero doesn't crash the execution %.
- Change history is stored and audited. Only authorised roles can edit.
- §18 row 30 passes. New screens are in the responsive matrix.

### Files to look at
`backend/src/semesters/semesters.ts`, `backend/src/reports/pnl-report.ts`,
`backend/src/chart-of-accounts/chart-of-accounts.builder.ts` (`isBudgetable`), `mobile/lib/features/reports/`.

---

## B3. Event scenario calculator (spec §11)

**Labels:** `backend`, `mobile`, `spec`, `good first issue` · **Size:** M

### Description
A planning block for an event: pessimistic / realistic / optimistic delegation counts, each with revenue and
variable cost per delegation, fixed costs and other revenue/costs. Show projected revenue, costs, P&L and
the break-even count side by side. The unit is a delegation (assumption A5, stored as a label).

### Acceptance criteria
- Pure calculation, unit-tested with decimals. Break-even only when revenue per delegation > variable cost.
- Never posts and never appears in the actual P&L.
- §18 row 31 passes. The screen is in the responsive matrix.

### Files to look at
`backend/src/reports/` (structure to copy), `mobile/lib/core/money/money.dart`, `docs/decisions.md` (A5).

---

## B4. To-Do list and reminders (spec §12)

**Labels:** `backend`, `mobile`, `spec`, `good first issue` · **Size:** M

### Description
Items to remember (planned purchases, actions): title, description, due date, priority, responsible
person (defaults to the logged-in user; the VP can reassign), status To Do / In Progress / Done, and an
optional expected amount and suggested account, both informational only.

### Acceptance criteria
- Completing an item does **not** post anything. Its money fields never reach P&L, treasury or the forecast automatically.
- Reassigning is VP-only, enforced on the backend. Every write is audited.
- §18 row 32 passes. Screens and sheets are in the responsive matrix.

### Files to look at
`backend/src/transactions/` (responsible-user rule `resolveResponsibleUser`), `backend/src/audit/`,
`mobile/lib/features/operations/`.

---

## B5. Cash-flow forecast (spec §13)

**Labels:** `backend`, `mobile`, `spec` · **Size:** L

### Description
Project Bank 1, Bank 2 and Petty Cash balances over a daily, weekly or monthly horizon. Inputs: current
balances, unpaid exchange amounts due (uncertain inflows), NC payables (future outflows), user-entered
assumptions, To-Do items **explicitly selected** by a user, member-held funds and amounts owed to members.
Outputs: inflows, outflows, net, lowest point and date, shortfall warnings, and base / optimistic / cautious scenarios.

### Acceptance criteria
- Unpaid receivables are never current cash. Handovers, reimbursements and transfers are never counted twice (tests).
- Nothing posts. Assumptions and data freshness are shown.
- §18 row 7 passes. Screens are in the responsive matrix.

### Files to look at
`backend/src/treasury/treasury.service.ts`, `backend/src/treasury/member-positions.ts`,
`backend/src/exchange/payment-status.ts`, `backend/src/dashboard/`. Depends on B1 and B4.

---

## B6. Notifications (spec §14.3)

**Labels:** `backend`, `mobile`, `spec` · **Size:** L

### Description
Alerts for: exchange amounts due, overdue or partly paid; missing contract status; NC payment due;
budget overrun or under-plan revenue; event scenario deficit; projected cash shortfall; overdue To-Dos,
unsettled member-held funds, overdue advances, unresolved reconciliation differences. Start with an
in-app notification list. Push notifications are a separate decision (record it in `decisions.md`).

### Acceptance criteria
- Each rule is a tested pure function on demo-like data. Rules for modules not built yet are left as `it.todo`.
- Notifications are read-only and never change financial data.
- The list screen is in the responsive matrix.

### Files to look at
`backend/src/dashboard/dashboard-summary.ts` (existing "older than 7 days" logic, A9),
`backend/src/exchange/payment-status.ts`, `mobile/lib/features/dashboard/`.

---

## B7. Friendlier UI and an optional original theme (R8)

**Labels:** `mobile`, `ux` · **Size:** L

### Description
A UX pass (plainer labels, fewer fields per screen, empty states, confirmation summaries) and an
**original** second theme as a token set with a "board game" feel, chosen per user in Profile and stored
locally. No Monopoly/Hasbro names, logos, art, or colour and layout scheme (gap analysis R8).

### Acceptance criteria
- Both themes pass `mobile/test/core/contrast_test.dart`.
- The responsive matrix gets a theme axis and stays green.
- The design-system screen shows both themes.

### Files to look at
`mobile/lib/core/theme/tokens/*`, `mobile/lib/core/theme/app_theme.dart`,
`mobile/test/responsive/responsive_matrix_test.dart`, `docs/gap-analysis-2026-11-07.md` (R8).

---

## B8. Simplified withdrawal reasons (R6), waiting for the VP

**Labels:** `mobile`, `backend`, `blocked`, `needs-vp` · **Size:** S

### Description
Replace the withdrawal natures with a short plain-words list, on one simpler screen. The exact list is
open question **Q8** in `decisions.md`. Don't build it until the VP answers. Petty Cash is already hidden
through `features.dart` (V4). Don't delete the backend path.

### Acceptance criteria
- The VP's list is recorded in `decisions.md` before any code.
- Movement form tests and treasury e2e pass. The form is in the responsive matrix.

### Files to look at
`mobile/lib/features/treasury/` (movement form), `backend/src/treasury/treasury-rules.ts`,
`docs/gap-analysis-2026-11-07.md` (R6), `docs/decisions.md` (V4, Q8).

---

## B9. Rotate the GIS token before release (D6)

**Labels:** `security`, `release-blocker` · **Size:** S

### Description
The GIS token was briefly pushed to the private repository (D6, code review §0). Before release, ask
AIESEC to rotate it, put the new token only in the production secret store and in each developer's own
`backend/.env`, and decide on the optional history rewrite (done by the repository owner).

### Acceptance criteria
- The old token is confirmed revoked, and the sync works with the new one.
- No token in the repository, CI or issue comments. `docs/code-review.md` §0 is ticked and D6 updated.

### Files to look at
`docs/decisions.md` (D6), `docs/code-review.md` §0, `backend/src/config/env.validation.ts`, `backend/src/exchange/redact-secret.ts`.

---

## B10. Upgrade Prisma 6 → 7

**Labels:** `backend`, `dependencies` · **Size:** M

### Description
Clears the remaining high `npm audit` advisories (`prisma`, `@prisma/config`, `deepmerge-ts`). Move
`package.json#prisma` to `prisma.config.ts` and apply the generator/client changes (code review §5).

### Acceptance criteria
- `npm audit` shows no high advisories from Prisma.
- Migrations, seed, demo seed, the Docker `app`/`dev`/`test` profiles and CI all green.
- `docs/code-review.md` §5 updated.

### Files to look at
`backend/package.json`, `backend/prisma/`, `backend/docker-entrypoint.sh`, `backend/test/global-setup.ts`, `docs/code-review.md` §5.

---

## B11. Upgrade Jest and ts-jest to the next major

**Labels:** `backend`, `dependencies` · **Size:** S

### Description
Clears the moderate/low Jest chain advisories. Keep it apart from functional changes (code review §5).
Check whether `--experimental-vm-modules` is still needed for the ESM-only Nest 12 packages.

### Acceptance criteria
- Unit and e2e suites run with the same counts as before. CI green. Code review §5 updated.

### Files to look at
`backend/package.json` (test scripts), `backend/test/jest-e2e.json`, `docs/code-review.md` §5.

---

## B12. Upgrade @nestjs/cli and schematics to 12, with TypeScript 6

**Labels:** `backend`, `dependencies` · **Size:** M

### Description
`@nestjs/schematics` 12 needs TypeScript 6 as a peer, so upgrade them together (code review §5). Clears
the glob, minimatch and fork-ts-checker advisories.

### Acceptance criteria
- Build, lint, typecheck, tests and the Docker `dev` hot reload all work. CI green. Code review §5 updated.

### Files to look at
`backend/package.json`, `backend/tsconfig*.json`, `backend/nest-cli*.json`, `docs/code-review.md` §5.

---

## B13. Follow up on typescript-eslint advisories

**Labels:** `backend`, `dependencies`, `good first issue` · **Size:** S

### Description
Already on the latest 8.x; the moderate advisories wait for an upstream fix (code review §5). Check
for a fixed release, upgrade, and update the table.

### Acceptance criteria
- Upgraded once a fix exists (or the issue stays open with a dated note). `npm run lint:check` passes.

### Files to look at
`backend/package.json`, `backend/eslint.config.mjs`, `docs/code-review.md` §5.

---

## B14. iOS build

**Labels:** `mobile`, `ios` · **Size:** M

### Description
The Flutter project has an `ios/` folder but has never been built or signed. Set the bundle ID (same
naming as D4), camera/photo permission texts in `Info.plist` for receipts, the App Transport Security
rule matching Android (plain HTTP only in debug), and document the build steps. Needs a Mac (or a
macOS CI runner) and an Apple developer account.

### Acceptance criteria
- `flutter build ios` succeeds, and the app runs on a simulator and a device against the dev backend.
- Receipt capture works with the permission prompts. Release builds require HTTPS.
- `mobile/README.md` documents the iOS steps.

### Files to look at
`mobile/ios/`, `mobile/android/app/src/debug/res/xml/network_security_config.xml`,
`mobile/lib/features/attachments/presentation/receipt_picker_sheet.dart`, `docs/decisions.md` (D4).

---

## B15. Upgrade Flutter and migrate to material_ui

**Labels:** `mobile`, `dependencies` · **Size:** M

### Description
CI and the maintainers use Flutter 3.47.9. Releases after 3.47 deprecate `package:flutter/material.dart`
and `GlobalMaterialLocalizations` in favour of `package:material_ui/material_ui.dart`. With a newer SDK,
`flutter analyze` reports a deprecation on almost every screen and test file, and CI fails. Upgrade the
SDK on purpose and migrate the imports in one PR, with no functional changes.

### Acceptance criteria
- The CI `flutter-version` (`.github/workflows/ci.yml`), `mobile/.metadata` and the imports are updated together in the same PR.
- `material_ui` is added to `pubspec.yaml`. Every `package:flutter/material.dart` import and every
  `GlobalMaterialLocalizations` use in `lib/` and `test/` is migrated.
- `flutter analyze` reports zero issues, and `flutter test` (including the responsive matrix and contrast tests) is green in CI.
- The Flutter version in `mobile/README.md` is updated. Screenshots of a few screens (demo data) show no visual change.

### Files to look at
`.github/workflows/ci.yml`, `mobile/.metadata`, `mobile/pubspec.yaml`, `mobile/lib/` (all screens),
`mobile/test/helpers.dart`, `mobile/test/responsive/layout_checks.dart`, `mobile/README.md`.
