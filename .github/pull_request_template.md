## What and why

<!-- One task per PR. What changes, in plain words, and why. Link the issue: Closes #… -->

## How it was tested

<!-- Commands run and what you checked by hand. -->

## Checklist

- [ ] Tests added or updated (backend unit/e2e, Flutter widget tests); spec §18 rows touched still have a test
- [ ] Ledger changes: entries balance, nothing counted twice, only `LedgerService` posts, no edit of posted rows
- [ ] Money stays `Decimal` / decimal strings (no float, double or JS `number`)
- [ ] Permissions enforced on the backend; every write is audited
- [ ] Every new or changed screen/sheet follows the responsive rules (`mobile/README.md`) and is in `mobile/test/responsive/responsive_matrix_test.dart`
- [ ] Spec or VP-decision questions recorded in `docs/decisions.md` (nothing guessed)
- [ ] Secret scan done: no tokens, keys, passwords or `.env` files in the diff; no real participant data
- [ ] UI changes: screenshots attached, **demo data only**
- [ ] CI is green (required before squash merge, also for admins)

## Screenshots

<!-- Before / after, demo data only. Delete this section if there is no UI change. -->
