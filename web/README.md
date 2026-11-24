# Lucky7 web

The Lucky7 (FinBardo) website: every feature of the mobile app for big screens, on the same NestJS API and
PostgreSQL database. React 19 + TypeScript + Vite + Tailwind CSS 3, TanStack Query, decimal.js for money.

- `npm run dev`: local site on http://localhost:5173 (API from `.env.development`).
- `npm test`: unit tests (Vitest). `npm run build`: production build in `dist/`.
- The API address comes from `.env.production` / `.env.development` (`VITE_API_BASE_URL=...`, not a secret;
  the repository ignores `.env*` files, so create them: production is
  `https://lucky7-api-745642031370.europe-west1.run.app`, development `http://localhost:3100`).
- Deploy: `docs/DEPLOYMENT.md` §13. Decisions: V39, V40 in `docs/decisions.md`.

Rules shared with the app (CLAUDE.md): money is exact decimal strings, TND only; only Done records post; the
server enforces roles (VIEWER read-only, Finance Manager changes go to Approvals); the site only hides buttons.
