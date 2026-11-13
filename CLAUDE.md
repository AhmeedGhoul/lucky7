# FinBardo — project rules

FinBardo is a mobile finance app for an AIESEC Local Committee in Tunisia.
The spec is `docs/spec.pdf` (v5.0). The VP Finance is the client: his recorded decisions in `docs/decisions.md`
override the spec where they conflict; the spec applies everywhere else; both win over the code.
Any new conflict is recorded in `docs/decisions.md`, never guessed.
Features hidden by VP decision (V2–V4) are hidden only through the flags in `mobile/lib/core/config/features.dart`;
never delete their backend code or tests.

## Repository layout (monorepo)
- `backend/` — NestJS + TypeScript, Prisma ORM, PostgreSQL (modular monolith)
- `mobile/` — Flutter app (Android + iOS)
- `docs/` — specification and project documentation

## Money
- Money is ALWAYS an exact decimal: Postgres `NUMERIC(14,3)`, Prisma `Decimal`, Dart `decimal` package.
- Never use float/double (or JS `number`) for money — not in code, DTOs, JSON or tests.
- Send money over the API as decimal strings (e.g. `"798.180"`).
- Currency is TND only. There is no currency field or selector.

## Accounting core: double-entry ledger
- Every Done financial event creates exactly one balanced journal entry (sum of debits = sum of credits),
  linked to its source record. Do it inside one database transaction.
- P&L, treasury balances (Bank 1, Bank 2, Petty Cash) and person balances are computed from journal lines.
  They are never stored as editable fields and never edited by hand.
- Only Done records post. Draft, Pending, To-Do items, budgets, forecasts, event scenarios,
  exchange amount-due records and unpaid National Committee payables NEVER post.
- Posted entries are immutable. A correction is a reversal entry with a reason (plus a new entry if needed),
  never an UPDATE or DELETE of posted rows.
- Never count money twice: transfers, handovers and reimbursements have no P&L effect.

## Roles and audit
- Exactly three roles (VP decision V15): `VP_FINANCE`, `FINANCE_MANAGER` and `VIEWER` (read-only: every write
  is refused by `RolesGuard`, the app hides the buttons).
- A new record's responsible user defaults to the logged-in user. Only `VP_FINANCE` can change a transaction's responsible user.
- Enforce permissions on the backend; the mobile app only hides UI.
- Every write (create, update, status change, reversal) is recorded in the audit log: actor, action, timestamp, before/after, source.

## Tests
- Every feature ships with tests.
- The acceptance table in spec section 18 is the source of truth; each row maps to at least one automated test.
- Ledger tests must check that entries are balanced and that nothing is double-counted.
- Mobile: every new or changed screen/sheet follows the "Responsive rules" in `mobile/README.md` and is
  added to `mobile/test/responsive/responsive_matrix_test.dart` in the same task.

## Conventions
- Code, comments and UI text are in English.
- Work in small steps; at the end of each task, explain what was done and why, in simple terms.
- Never run `git commit`, `git push` or `git rebase`, and never create pull requests: the user does all git
  operations. When a step is done and tests pass, stop and give a suggested commit message
  (Conventional Commits format, with a short body) and the list of files changed.
- Suggested commit messages must never contain `Co-Authored-By` or any other attribution line; the user
  commits as themselves only.
- Before suggesting any commit, check the changed and staged diff (`git diff`, `git diff --cached`, and
  untracked files) for secrets: tokens, keys, passwords, long random strings, `.env` files. If any are found,
  stop and report them instead of suggesting the commit.
- Open questions about the spec are tracked in `docs/decisions.md` (decisions + open questions) — don't guess silently.
