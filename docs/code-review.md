# FinBardo — Code Review

Date: 2026-11-04 · Scope: `backend/`, `docker-compose.yml`, `docs/` · Review only, no code changed.

Reference rules: `CLAUDE.md`, `docs/spec.pdf` (v5.0). `docs/decisions.md` (renamed from `docs/open-questions.md` on 2026-11-05)
holds the decisions and the questions still open. **`mobile/` does not exist**, so the Flutter checks (architecture, Riverpod,
secure storage, dio interceptor, rebuilds) are N/A.

## 0. Blocking before release

- [ ] **Rotate `EXPA_API_TOKEN`.** The live GIS token was briefly pushed to the private repository
  (commits `997e8d4` and `0bc0f71`, later redacted in `0ec05d7`). Decision (2026-11-07, see D6 in
  `docs/decisions.md`): keep using it during development, and ask AIESEC to rotate it before release.
- [ ] **Consider a history rewrite** (e.g. `git filter-repo`) to remove the token from those commits.
  Done by the user, since it rewrites shared history. Rotation is the real fix; the rewrite only cleans up.

## 1. Summary

**Overall state: good.** The accounting core is unusually well protected. The rules are enforced in the
service code *and* in PostgreSQL, so a coding mistake can't easily corrupt the ledger. No Critical
issue (wrong amounts, double counting, exploitable flaw) was confirmed. The main risks are one concurrency
gap in reimbursements, audit rows that aren't atomic for `/users`, and missing HTTP hardening (rate limit,
helmet, CORS, production-secret check).

### Strengths
- **Ledger defended in the database**: a deferred trigger checks every entry is balanced with at least 2 lines; triggers forbid
  UPDATE/DELETE/TRUNCATE on `journal_entries`, `journal_lines` and `audit_logs`; a partial unique index
  `journal_entries_source_posted_once` makes posting idempotent per source; a line-level trigger checks the account is postable and has a person when required.
- **Only `LedgerService` creates journal entries** (`ledger.service.ts:83`, `:133`). No other `journalEntry.create` exists.
- **Corrections are reversals with a reason** (CHECK constraint plus service check). Done transactions can't be edited.
- **Money**: `NUMERIC(14,3)` everywhere, `IsMoney` accepts strings only, `toMoney` rejects JS numbers, API output
  uses `toFixed(3)`. No `float`, `parseFloat` or `Number()` on money anywhere.
- **Concurrency**: conditional `updateMany` on status changes; Postgres advisory locks in `TreasuryGuard`
  taken in a stable order (no deadlocks); no-overdraw check done under the lock.
- **Auth**: HS256 pinned, global JWT guard (deny by default), role re-read from the DB on every request,
  refresh tokens hashed (SHA-256), rotated, and revoked as a family on reuse; bcrypt cost 12 with a dummy hash
  (no timing leak); same error message for unknown email and wrong password; failed logins audited.
- "Only VP Finance can change the responsible user" is enforced on the backend, and refused attempts are audited (`transactions.service.ts:404-433`).
- Strict validation: `whitelist` + `forbidNonWhitelisted` (mass-assignment safe); 500 errors don't leak internals.
- No raw SQL injection risk: the only raw query is a tagged template (`treasury-guard.ts:79`).

### Top 5 risks
1. **H1** A reimbursement and a transaction reversal running at the same moment can leave a cancelled expense marked as reimbursed.
2. **H2** `/users` writes and their audit rows aren't saved together, so an audit row can be missing.
3. **H3** No global rate limit (only `/auth/login` is throttled, in memory).
4. **H4** No helmet, no CORS policy, no HTTPS / production-secret check.
5. **M3** Several report and history endpoints return unbounded lists (no pagination).

### Check results
| Check | Result |
|---|---|
| `npx tsc --noEmit` | ✅ 0 errors |
| `npm run lint:check` | ✅ 0 problems |
| Unit tests (`jest`) | ✅ 15 suites, 131/131 pass |
| E2E tests (`npm run test:e2e`) | ⚠️ **Not run by the reviewer**: global setup runs `prisma migrate reset` on `finbardo_test`, and Prisma blocks AI agents from running it without explicit user consent. Run it yourself: `cd backend && npm run test:e2e` |
| Acceptance table (§18) | 16 rows are `it.todo` (Exchange, National Committee, forecast modules not built yet) |
| `npm audit` | 33 vulns: 5 high, 23 moderate, 5 low (details in M8). Still 33 after the safe `npm audit fix` of batch 4 (§5) |
| Secrets in git history | ✅ none; `.env` is git-ignored; `.env.example` has placeholders only |
| Flutter analyze/test | N/A (no `mobile/`) |

## 2. Issues

| ID | Sev | Category | File:line | Problem | Impact | Proposed fix | Effort | Status |
|---|---|---|---|---|---|---|---|---|
| H1 | High (To verify) | Accounting / concurrency | `backend/src/transactions/transactions.service.ts:267-275`, `backend/src/treasury/treasury.service.ts:256-263` | `reverse()` counts active reimbursements **before** the DB transaction and without the member's `OWED_TO_MEMBERS` lock. `reimbursement()` reads the expense status without a row lock. If both run at once: the reimbursement reads DONE → the reversal sets VOIDED and waits on the lock → the reimbursement commits → the reversal passes the guard if the member is owed other money. | A VOIDED expense keeps an active reimbursement: the member is paid for a cancelled expense, and their other "owed" amounts drop. | Inside the reversal tx: lock `memberKey(OWED_TO_MEMBERS, memberId)` first, then re-count allocations. In reimbursement: `SELECT … FOR UPDATE` the events. Add a concurrency e2e test. | M | Fixed (batch 1) |
| H2 | High | Audit | `backend/src/audit/audit.interceptor.ts:125-161`, `backend/src/users/users.service.ts:473-480` | For routes without `@AuditedInService` (`/users`), the audit row is written after the handler has committed, as a separate statement. The user update and token revocation are also two non-transactional writes. | If the audit insert fails (or the process dies), the user change is kept with no audit row, which breaks the "every write is audited" rule. A crash between the two writes could leave a deactivated user's refresh tokens alive. | Audit inside `UsersService` in one `$transaction` with the update and revocation; mark the controller `@AuditedInService()`. Keep the interceptor only as a fallback. | S | Fixed (batch 2) |
| H3 | High | Security / rate limit | `backend/src/auth/auth.module.ts:34`, `backend/src/app.module.ts:36-42` | `ThrottlerModule.forRoot({limit:100})` is never applied: `ThrottlerGuard` isn't an `APP_GUARD`. Only `/auth/login` is throttled. `/auth/refresh` and all business routes have no limit. Storage is in memory, and there is no `trust proxy` (behind a proxy, `req.ip` is the proxy's IP). | Brute force or DoS on refresh and the API; the login limit resets when the server restarts. | Register `ThrottlerGuard` as `APP_GUARD`; add `@Throttle` on refresh; set `app.set('trust proxy', 1)` in prod; plan a Redis store if several instances run. | S | Fixed (batch 3) |
| H4 | High | Security / HTTP | `backend/src/main.ts:5-9`, `backend/src/app.setup.ts:8-16`, `backend/src/config/env.validation.ts:37-38` | No `helmet`; CORS not configured; nothing enforces HTTPS; `JWT_ACCESS_SECRET` only needs 32+ characters, so prod can boot with the `.env.example` placeholder secret. | Missing security headers; anyone who knows the public placeholder could forge tokens on a misconfigured deployment. | Add `helmet()`; `enableCors({origin: allowList})` (the mobile app doesn't need browser CORS, so deny by default); in `NODE_ENV=production`, refuse the placeholder or a low-entropy secret; document TLS termination. | S | Fixed (batch 3) |
| M1 | Medium | Accounting rule | `backend/src/transactions/transactions.service.ts:531-571` | List daily totals are summed from `financial_events.amount` (status DONE), not from journal lines. | Two sources of truth; totals could drift from the ledger if posting rules change. | Aggregate the journal lines of `FINANCIAL_EVENT` entries (net of reversals), or label these clearly as "book totals". | M | Open |
| M2 | Medium | Duplication | `backend/src/ledger/ledger.service.ts:189-229` | `pnlSummary` is used only by `test/ledger.e2e-spec.ts`; production P&L is `PnlService`/`buildPnlReport`. | Two P&L formulas can diverge; tests prove the wrong one. | Make tests use `PnlService`, then delete `pnlSummary` (or have `PnlService` use it). | S | Fixed (batch 5) |
| M3 | Medium | Performance | `backend/src/treasury/treasury.service.ts:423-438`, `backend/src/reports/pnl.service.ts:86-93`, `backend/src/treasury/reconciliation.service.ts:199-207`, `backend/src/people/person-statement.service.ts` (`statement`) | Unbounded `findMany` with no pagination; statement flows are summed in memory from all records. | Slow responses and memory spikes as data grows over semesters. | Add `page/pageSize` (cursor on `entryDate,createdAt`); move the sums to SQL `groupBy`. | M | Fixed (batch 5); person statement `history` list still unpaged |
| M4 | Medium | Consistency | `backend/src/treasury/reconciliation.service.ts:80-86` | The `expected` book balance is read outside the tx with no lock on the location. | The snapshot could miss a movement committed at the same moment, so a false difference is shown. | Compute it inside the `$transaction` after `guard.lock(tx, account.id)`. | S | Done (batch 6): lock + balance read inside the tx |
| M5 | Medium | Error handling | `backend/src/treasury/treasury.service.ts:710-719` | Every Prisma `P2002` error is reported as "location already has an opening balance". | Misleading message for any other unique violation. | Check `e.meta?.target` / the index name before choosing the message. | S | Done (batch 6): message chosen by index (`isUniqueViolation`) |
| M6 | Medium | Maintainability | `backend/src/treasury/treasury.service.ts` (783 lines), `backend/src/transactions/transactions.service.ts` (716); `transactions.service.ts:325-370` ≈ `treasury.service.ts:509-556` | Large services; the "journal entries + audit history" detail view is duplicated. Also `money()` and `resolveRange()` are duplicated. | Harder to change safely. | Extract a `SourceHistoryService` and a shared `resolveRange`; split treasury queries from commands. | M | Open |
| M7 | Medium | Error handling | `backend/src/common/filters/all-exceptions.filter.ts:78-84` | Non-HTTP errors (Prisma P2002/P2003, DB trigger `check_violation`) all become generic 500s. | Safe, but the client gets no useful message, and real 4xx cases are logged as server errors. | Map known Prisma codes and SQLSTATE `23514` to 409/400. | S | Done (batch 6): `common/prisma-errors.ts` + filter |
| M8 | Medium | Dependencies | `backend/package.json` | `npm audit`: **high**: multer (via `@nestjs/platform-express` 11.2.8, the latest 11.x; the fix is Nest 12) and prisma/@prisma/config/deepmerge-ts (fix = prisma 7). Moderate/low: jest 30 / ts-jest chain, @nestjs/cli chain, typescript-eslint (dev only). | Multer DoS reaches production as soon as file uploads exist. | Safe `npm audit fix` applied (batch 4); every remaining fix needs a major upgrade, see §5. | S/M | Partly done (batch 4); rest deferred (§5) |
| M9 | Medium (To verify) | Performance | `backend/prisma/schema.prisma:227-229, 265-266` | No index on `financial_events(memberId)`, `(counterpartyId)`, `(responsibleUserId)`; `payment_movements(personId)` is covered only by `(personId,type)` (good as a prefix). Statement and list filters use them. | Sequential scans on person statements as data grows. | Add the indexes after checking with `EXPLAIN ANALYZE`. | S | Open |
| L1 | Low | Dead code | `backend/prisma/schema.prisma:254-256`, `backend/.env.example:11-14` | `PaymentMovement.linkedEventId` ("legacy") is unused in `src/`. The `S3_*` variables are neither validated in `env.validation.ts` nor read (no attachment upload exists yet). | Confusion. | Drop the column in a migration; add S3 validation when the attachments module lands. | S | Open |
| L2 | Low | Performance | `backend/src/treasury/treasury.service.ts:392-412` | `balances()` runs 8 aggregate queries (5 of them one after another). | A few ms per call. | One `groupBy` on the system accounts. | S | Open |
| L3 | Low | Config | `backend/src/auth/auth.service.ts:114`, `backend/src/auth/refresh-token.service.ts:39` | TTL defaults (900, 30) repeated next to env validation. | Defaults can drift. | Read the validated config only. | S | Open |
| L4 | Low | Magic values | `backend/src/treasury/treasury.service.ts:744`, `backend/src/transactions/transactions.service.ts:582-583` | Open range bounds are inconsistent (`'2000-01-01'` vs `'0001-01-01'`). | Treasury history ignores entries before 2000 (unlikely, but silent). | Shared `MIN_DATE`/`MAX_DATE` constants in `common/dates.ts`. | S | Open |
| L5 | Low | Tests | `backend/test/acceptance.e2e-spec.ts` | 16 `it.todo` acceptance rows (modules not built). | Visible debt, as intended. | Turn each into a test when its module ships. | — | Open |

## 3. Before / after (High issues)

### H1 — reversal vs reimbursement race
```ts
// BEFORE  transactions.service.ts:267
const activeReimbursements = await this.prisma.reimbursementAllocation.count({
  where: { financialEventId: id, movement: { reversedAt: null } },
});
if (activeReimbursements > 0) throw new ConflictException(/* … */);
return this.prisma.$transaction(async (tx) => {
  const { count } = await tx.financialEvent.updateMany(/* DONE -> VOIDED */);
```
```ts
// AFTER
return this.prisma.$transaction(async (tx) => {
  if (existing.paymentSource === PaymentSource.PERSONAL_FUNDS && existing.memberId) {
    const owed = await loadOwedAccountId(tx);
    await this.guard.lock(tx, TreasuryGuard.memberKey(owed, existing.memberId)); // same lock as reimbursement()
  }
  const active = await tx.reimbursementAllocation.count({
    where: { financialEventId: id, movement: { reversedAt: null } },
  });
  if (active > 0) throw new ConflictException('This expense has been reimbursed; reverse the reimbursement first');
  const { count } = await tx.financialEvent.updateMany(/* DONE -> VOIDED */);
  // …
```
Also in `reimbursement()`: read the events with `SELECT … FOR UPDATE` (via `$queryRaw` with `Prisma.sql`, ids as parameters)
before checking `status`.

### H2 — non-atomic audit for users
```ts
// BEFORE  users.service.ts:473
const user = await this.prisma.user.update({ where: { id }, data: dto });
if (dto.isActive === false) await this.prisma.refreshToken.updateMany(/* … */);
// audit written later by AuditInterceptor, outside any transaction
```
```ts
// AFTER
return this.prisma.$transaction(async (tx) => {
  const user = await tx.user.update({ where: { id }, data: dto });
  if (dto.isActive === false)
    await tx.refreshToken.updateMany({ where: { userId: id, revokedAt: null }, data: { revokedAt: new Date() } });
  await this.audit.record({ actorUserId: actorId, action: 'user.updated', entityType: 'User', entityId: id,
    before: redact(toPublicUser(existing)), after: redact(toPublicUser(user)) }, tx);
  return toPublicUser(user);
});
// controller: @AuditedInService()
```

### H3 — global rate limit
```ts
// BEFORE  app.module.ts
providers: [
  { provide: APP_GUARD, useClass: JwtAuthGuard },
  { provide: APP_GUARD, useClass: RolesGuard },
```
```ts
// AFTER
providers: [
  { provide: APP_GUARD, useClass: ThrottlerGuard }, // applies ThrottlerModule defaults everywhere
  { provide: APP_GUARD, useClass: JwtAuthGuard },
  { provide: APP_GUARD, useClass: RolesGuard },
// auth.controller.ts: @Throttle({ default: { limit: 10, ttl: 60_000 } }) on POST /auth/refresh
// main.ts (prod behind a proxy): app.getHttpAdapter().getInstance().set('trust proxy', 1)
```

### H4 — HTTP hardening and production secret
```ts
// BEFORE  main.ts
const app = await NestFactory.create(AppModule);
configureApp(app);
```
```ts
// AFTER
const app = await NestFactory.create(AppModule);
app.use(helmet());
app.enableCors({ origin: process.env.CORS_ORIGINS?.split(',') ?? false });
configureApp(app);
```
```ts
// env.validation.ts — AFTER, inside validateEnv()
if (env.NODE_ENV === 'production' && /change-me/i.test(env.JWT_ACCESS_SECRET))
  throw new Error('JWT_ACCESS_SECRET is the example placeholder; generate a real secret');
```

## 4. Fix plan (small, testable batches)

1. **Batch 1 — H1**: locking and the in-tx re-check in `reverse()`, `FOR UPDATE` in `reimbursement()`; an e2e test that
   fires a reimbursement and a reversal at the same time and asserts exactly one wins and the ledger stays balanced.
2. **Batch 2 — H2**: transactional user update + audit; e2e test checks that the audit row exists and that tokens are revoked.
3. **Batch 3 — H3 + H4**: global throttler, refresh throttle, trust proxy, helmet, CORS, prod secret check;
   e2e tests for 429 and for the security headers; unit test for env validation.
4. **Batch 4 — M8**: `npm audit fix`; separate PR for prisma 7 / jest upgrades with the full test run.
5. **Batch 5 — M1–M7, M9**: ledger-based list totals, a single P&L implementation, pagination, reconciliation lock,
   error mapping, service extraction, indexes (EXPLAIN before/after).
6. **Batch 6 — Low**: dead column/config, `balances()` groupBy, constants.

## 5. Deferred dependency upgrades

Batch 4 ran `npm audit fix` **without `--force`** on 2026-11-05. It changed one package
(`babel-plugin-istanbul` 8.0.0 → 8.0.2, dev only), and tsc, lint and unit tests still pass. The count stayed at
**33 (5 high, 23 moderate, 5 low)**: npm prints "fix available", but every remaining fix is outside the
semver ranges in `package.json`, so it needs a major upgrade. These are deferred on purpose and each one
gets its own PR with the full unit and e2e run.

| Upgrade | Advisories it clears | Runtime or dev | Why deferred |
|---|---|---|---|
| ~~`@nestjs/*` 11 → 12 (`platform-express`, `core`, `common`, `testing`)~~ **Done (step 7a, 2026-11-08)** | multer (DoS via async fileFilter, **high**): cleared. path-to-regexp: not affected | **Runtime** | See "NestJS 12 upgrade" below. |
| `prisma` / `@prisma/client` 6 → 7 | @prisma/config, deepmerge-ts (**high**) | Dev tooling: they come in through the `prisma` CLI, which is a devDependency; `@prisma/client` isn't flagged | Breaking: new `prisma.config.ts` (the e2e output already warns `package.json#prisma` is deprecated), and generator/client changes. |
| `jest` 30 → next major, `ts-jest` | @jest/*, babel-jest, jest-* chain (moderate/low) | Dev only | Test-runner major; keep it apart from functional changes. |
| `@nestjs/cli` + `@nestjs/schematics` 11 → 12 | glob, minimatch, deepmerge, fork-ts-checker (moderate/low) | Dev only (build tooling) | Still deferred after step 7a: `@nestjs/schematics` 12 (required by CLI 12) needs **TypeScript 6** as a peer, a major tooling upgrade. Do it together with TypeScript 6. CLI 11 builds the Nest 12 app fine. |
| `typescript-eslint` | @typescript-eslint/* (moderate) | Dev only | Already on the latest 8.x (8.72.1); waiting for an upstream fix. |

### NestJS 12 upgrade (step 7a, 2026-11-08)

Upgraded: `@nestjs/common`, `core`, `platform-express`, `testing` 11.2.8 → 12.4.0; `@nestjs/config` 4 → 12.1.1;
`@nestjs/jwt` 11 → 12.0.4; `@nestjs/schedule` 6 → 12.0.3. `@nestjs/throttler` 6.7.1 already supports Nest 12.
`platform-express` now brings `multer@2.5.0` and `express@5.3.0`; `path-to-regexp` stays 8.4.2.
Not touched: Prisma 6, Jest 30, TypeScript 5, `@nestjs/cli`/`schematics` 11.

Breaking changes from the official migration guide, checked against our code:

| Change | Effect here |
|---|---|
| Nest packages are ESM-only (CommonJS apps load them with `require(esm)`) | App: no change (Node 26, `nodenext`). **Jest:** it only loads ESM natively when `vm.SourceTextModule` exists, so the `test*` scripts now run Jest with `node --experimental-vm-modules`. Run tests through `npm test` / `npm run test:e2e`, not plain `npx jest` |
| Node ≥ 20.19 / 22.12 | We run Node 26 |
| `@nestjs/schematics` 12 needs TypeScript 6 | CLI/schematics kept on 11 (row above) |
| Lifecycle hooks run in hierarchy order | Only Prisma connect/disconnect and the exchange scheduler use hooks; e2e green |
| `@Optional()` no longer inherited, pipe typing changes | Not used / no custom pipes |
| `ConsoleLogger` structured params | We log strings and stacks only; log format only, no API change |
| Express adapter error mapping reworked, request draining on shutdown | Our `AllExceptionsFilter` builds every error body; e2e checks the shapes |
| Config Joi/`libraryOptions`, NATS, GraphQL, Terminus, webpack | Not used |

Audit: **33 (5 high, 23 moderate, 5 low) → 31 (3 high, 23 moderate, 5 low)**. `multer` and `@nestjs/platform-express`
are gone from the report. Remaining highs are Prisma 7 only (`prisma`, `@prisma/config`, `deepmerge-ts`).
Still deferred: Prisma 7, Jest next major / ts-jest, `@nestjs/cli` 12 + TypeScript 6, typescript-eslint (upstream).
The "plain `npm audit fix` downgrade" warning below is now moot for multer, but the rule stays: don't run it.

### path-to-regexp check (batch 6, 2026-11-05)

**Answer: our current routes are not affected.**

- Installed version: `path-to-regexp@8.4.2`, one copy (via `@nestjs/core`, `@nestjs/platform-express`,
  `express` → `router`). The current `npm audit` (still 33: 5 high, 23 moderate, 5 low) no longer lists it.
- The 8.x ReDoS advisories need route patterns with wildcards (`*name`), optional groups (`{...}`) or several
  parameters inside one path segment. Every route we have uses only static segments and simple `:param`
  segments (e.g. `treasury/locations/:location/movements`, `reports/pnl/accounts/:accountId/entries`).
- Patterns are written by us and compiled once at startup; request URLs are only matched against them, never
  turned into patterns.
- **Rule:** re-check this before adding a route with `*` or `{}`; the Nest 12 upgrade removes the question.

### Plain `npm audit fix` for multer (tried and reverted, 2026-11-05)

`npm audit` says the multer advisory is "fix available via `npm audit fix`", but that "fix" is a **downgrade**.
The safe range for multer is outside what 11.2.8 depends on, so npm moved `@nestjs/platform-express` back:

| Package | Before | After `npm audit fix` |
|---|---|---|
| `@nestjs/platform-express` | 11.2.8 | 11.1.1 |
| `multer` | 2.4.0 | 1.4.5-lts.2 (old, unmaintained 1.x line) |
| `express` (platform-express copy) | 5.2.1 | 5.1.0 |
| `path-to-regexp` (new nested copy) | — | 8.2.0 (**inside the vulnerable 8.0.0–8.3.0 range**) |
| `cors` | 2.8.6 | 2.8.5 |
| new 1.x helpers for multer 1.x | — | concat-stream, readable-stream 2, mkdirp 0.5, … |

The total stayed at 33 and path-to-regexp showed up in the audit again. The lockfile was reverted to the
committed version (`git checkout package-lock.json && npm ci`). **Conclusion:** multer still needs the NestJS 12
upgrade (row above). Don't run plain `npm audit fix` on this project while it offers this downgrade.

