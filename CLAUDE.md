# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview
EventHub is a full-stack event ticket booking platform built for QA training. Users browse events, book tickets, manage bookings, and create events. Each user operates in an isolated sandbox (see "Per-user sandbox" below).

- **Frontend** (`frontend/`, port 3000): Next.js 14 App Router, React 18, Tailwind, React Query v5. Mixed `.tsx`/`.jsx`; shared types in `frontend/types/index.ts`, API clients and hooks in `frontend/lib/`.
- **Backend** (`backend/`, port 3001): Express + Prisma 5 + MySQL 8, plain JavaScript with JSDoc (no TypeScript). JWT auth (7-day expiry), bcryptjs, express-validator.
- **E2E tests** (`tests/`): Playwright, Chromium only.

## Commands
Run from the repo root unless noted.

```bash
npm run setup        # install backend + frontend deps
npm run dev          # backend (nodemon) + frontend (next dev) concurrently
npm run migrate      # prisma migrate dev
npm run seed         # seed the 10 static events
npm run build        # next build (frontend)
npm run lint         # next lint (frontend)

npm test                                                    # all Playwright tests
npx playwright test tests/<file>.spec.js --reporter=line    # single file
npx playwright test -g "<test title>"                       # single test by title
npm run test:ui / npm run test:report

docker compose run --rm --build playwright                                   # Playwright suite in Docker (no host Node/browsers needed)
docker compose run --rm --build playwright tests/<file>.spec.js --reporter=line  # args replace the default reporters
```

Checks CI runs on PRs (`.github/workflows/ci.yml`) that you can reproduce locally:
```bash
cd backend && node --check server.js && node --check app.js && npx prisma validate && npx prisma format && npx prisma generate
cd frontend && npx tsc --noEmit && npm run build
```
`prisma format` must produce no diff — CI fails if `schema.prisma` isn't pre-formatted.

Local setup needs `backend/.env` (`DATABASE_URL`, `PORT`, `NODE_ENV`, JWT/CORS settings; template in `backend/.env.example`, validated in `backend/src/config/env.js`) and `frontend/.env.local`. Swagger UI: http://localhost:3001/api/docs. Health: `GET /health`.

**Playwright targets the live site, not localhost:** `baseURL` in `playwright.config.ts` is `https://eventhub.rahulshettyacademy.com`. Change it (or override) to test local changes.

## Architecture
Backend is layered: `routes/` (with Swagger JSDoc) → `controllers/` → `services/` (business rules) → `repositories/` (Prisma) → MySQL. Input validation lives in `validators/`; auth and error handling in `middleware/`. Routes are mounted in `backend/app.js` under `/api/auth`, `/api/events`, `/api/bookings`.

**Per-user sandbox:** Events with `isStatic: true` (seeded) are shared and immutable; user-created events carry `userId`. Repositories scope queries with `OR: [{ isStatic: true }, { userId }]`, so every event/booking lookup must pass the current user's id. Bookings are always user-owned; cross-user access returns "Access Denied".

## Key Business Rules
- Max 6 user-created events and max 9 bookings per user — the oldest is pruned (FIFO) on overflow.
- Booking ref's first character = event title's first character (uppercase).
- Seat count decreases on booking and is restored on cancellation.
- Refund eligibility is client-side: 1 ticket = eligible, >1 = not eligible.

Full domain details (API reference, UI selectors, user flows): `.claude/skills/eventhub-domain/`.

## Testing Conventions
- Test files: `tests/<feature-name>.spec.js` (JavaScript).
- Follow `.claude/skills/playwright-best-practices/SKILL.md`.
- Locator priority: data-testid > role > label/placeholder > ID > CSS class.
- No `page.waitForTimeout()` — wait with `expect(...).toBeVisible()` etc.
- Tests are self-contained (login → action → assert); add step comments.
- Test account: `rahulshetty1@gmail.com` / `Magiclife1!`.

## Project Skills
In `.claude/skills/`: `generate-tests`, `review-tests`, `create-scenarios`, `test-strategy`, `playwright-best-practices`, `eventhub-domain`.

## CI/CD
- `ci.yml` — PR checks on `main`: backend syntax + Prisma checks, frontend type-check + build, and a read-only schema-drift check that SSHes to production (`prisma migrate diff`).
- `deploy.yml` — **manual trigger only** (auto-deploy on push is disabled until server secrets are configured): reruns `ci.yml` as a gate, then deploys over SSH (`prisma migrate deploy`, `prisma generate`, pm2 reload).
- `playwright.yml` — on push to `main`: runs the E2E suite against the live site and uploads the HTML report (30-day artifact). Pinned to `ubuntu-24.04` because Playwright 1.58 doesn't support `ubuntu-latest` yet.

The Docker image tag (`mcr.microsoft.com/playwright:v1.58.2-noble` in `Dockerfile`) must match the `@playwright/test` version in `package-lock.json`, or the browsers won't be found. `docker-compose.yml` bind-mounts `tests/` and `playwright.config.ts`, so test edits don't need a rebuild.
