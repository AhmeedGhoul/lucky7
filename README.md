# FinBardo

Mobile finance app for an AIESEC Local Committee in Tunisia.
Spec: [`docs/spec.pdf`](docs/spec.pdf) · Project rules: [`CLAUDE.md`](CLAUDE.md)

| Folder     | What it is                                   |
| ---------- | -------------------------------------------- |
| `backend/` | NestJS + TypeScript API, Prisma, PostgreSQL  |
| `mobile/`  | Flutter app for Android + iOS (coming later) |
| `docs/`    | Specification and project docs               |

## Getting started (local development)

### Prerequisites
- Node.js 22+ and npm
- Docker with Docker Compose

### 1. Start the database and file storage
From the repository root:

```bash
docker compose up -d     # starts PostgreSQL 16 and S3-compatible storage
docker compose ps        # wait until both show "(healthy)"
```

| Service    | Address                 | Login (dev defaults)          |
| ---------- | ----------------------- | ----------------------------- |
| PostgreSQL | `localhost:5432`        | `finbardo` / `finbardo`       |
| Storage S3 | `http://localhost:9000` | `finbardo` / `finbardo-secret` |
| Storage UI | `http://localhost:9001` | same as above                 |

Data lives in the named volumes `postgres_data` and `storage_data`, so it survives restarts.
`docker compose down` stops the services and keeps the data; `docker compose down -v` **deletes** it.

> Storage uses [RustFS](https://github.com/rustfs/rustfs), a MinIO-compatible server, because MinIO
> no longer publishes public Docker images. The backend uses only the standard S3 API.

### 2. Start the backend

```bash
cd backend
cp .env.example .env     # first time only
npm install              # also generates the Prisma client
npm run start:dev        # http://localhost:3000, reloads on file changes
```

Check it works:

```bash
curl http://localhost:3000/health
# {"status":"ok","database":"up","timestamp":"..."}
```

`/health` returns **503** if the database is unreachable.

### Useful backend commands

| Command                  | What it does                                      |
| ------------------------ | ------------------------------------------------- |
| `npm run start:dev`      | Run the API in watch mode                         |
| `npm test`               | Unit tests (Jest, `src/**/*.spec.ts`)             |
| `npm run test:e2e`       | End-to-end tests (needs `docker compose up`)      |
| `npm run lint`           | ESLint, auto-fixing what it can                   |
| `npm run format`         | Prettier formatting                               |
| `npm run prisma:migrate` | Create/apply a database migration                 |
| `npm run prisma:studio`  | Browse the database in a web UI                   |

### API error format
Every error has the same JSON shape:

```json
{
  "statusCode": 400,
  "error": "Bad Request",
  "message": "Validation failed",
  "details": ["name must be a string"],
  "path": "/echo",
  "timestamp": "2026-11-04T10:00:00.000Z"
}
```

`details` appears only for validation errors.
