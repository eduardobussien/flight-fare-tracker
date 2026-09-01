# Flight Fare Tracker

[![CI](https://github.com/eduardobussien/flight-fare-tracker/actions/workflows/ci.yml/badge.svg)](https://github.com/eduardobussien/flight-fare-tracker/actions/workflows/ci.yml)

A personal web app that tracks flight fares across the airports near **Cedar City, Utah**, saves the history over time, and surfaces the best options. It also flags **oneworld** flights (the owner earns oneworld points via Iberia). It's both a genuine personal tool and a portfolio piece.

Instead of scraping travel sites, a scheduled job calls an aggregator flight API for a fixed set of routes and writes every result to a local SQLite database. The dashboard reads from that accumulated history, so opening the app is instant and free, and price *trends* become visible over time.

> **Status: Phase 0 complete.** Project scaffolded, SQLite wired up, and the flight provider returns **mock** data (no real API calls yet). See the build phases below.

## Tech stack

- **Next.js** (App Router, TypeScript): UI plus server-side API routes in one project. The flight API is only ever called server-side, so the key stays secret.
- **SQLite** via `better-sqlite3`: one file, zero setup. The schema is vendor-neutral, so a later swap to Postgres stays trivial.
- **Tailwind CSS** for styling.
- Charting (Recharts) arrives in Phase 2.

## Project layout

```
app/
  page.tsx            Phase 0 dashboard, reads routes/fares from SQLite (server component)
  api/health/route.ts GET /api/health, a DB sanity summary as JSON
lib/
  db.ts               SQLite connection, schema bootstrap, row/app mappers
  schema.ts           Canonical schema (single source of truth)
  types.ts            App-normalized shapes (Route, Fare, Airport, ...)
  repository.ts       The query layer, where all SQL lives
  flightProvider.ts   The provider boundary, returns normalized Fare[] (MOCK in Phase 0)
  oneworld.ts         oneworld carrier list plus is-oneworld checks
  seedData.ts         Origins, destinations, and airport metadata (data, not hardcoded)
scripts/
  seed.ts             `npm run db:seed`, seeds routes and airports
  fetchMock.ts        `npm run fetch:mock`, runs the (mock) fetch job and persists fares
tests/                `npm test`, unit tests for the pure logic (node:test)
data/                 SQLite file lives here (git-ignored; created on first run)
```

## Getting started

Requires Node 18+ (developed on Node 24).

```bash
npm install
```

### Environment

Configuration lives in `.env.local` (git-ignored, never commit it). Create it with:

```
# Skyscanner via RapidAPI. Paste your key here. Unused in Phase 0 (mock data).
RAPIDAPI_KEY=your-rapidapi-key-here

# "mock" (default) = fake fares, no network. "live" = real provider (Phase 1+).
FLIGHT_PROVIDER_MODE=mock

# Optional: override the SQLite location (defaults to ./data/flight-fares.db)
# FLIGHT_FARE_DB_PATH=./data/flight-fares.db
```

### Run it (Phase 0)

```bash
npm run db:seed      # seed routes (CDC/SGU/SLC/LAS x LPA/TFN) and airports
npm run fetch:mock   # write mock fares for every active route
npm run dev          # start the app at http://localhost:3000
```

Open <http://localhost:3000> to see the dashboard, or hit <http://localhost:3000/api/health> for a JSON summary.

Run `npm run fetch:mock` again (say, on another day) to accumulate a second set of timestamped fare rows per route. That history is what powers the trend chart later.

### Tests

```bash
npm test
```

Unit tests (Node's built-in `node:test`, no extra dependencies) cover the oneworld matching logic and the mock provider's output contract.

## Data model

`routes` (origin to destination, plus an active flag), `fares` (price, currency, marketing/operating carrier, `is_oneworld`, departure/return date, `fetched_at`), and an optional `airports` table (coordinates plus drive-minutes-from-Cedar-City) for the drive-time "true cost" stretch feature. The full schema is in [`lib/schema.ts`](lib/schema.ts).

## Design principles

- The flight API key is **never** exposed client-side. All provider calls are server-side.
- The DB **is** the cache, so live API calls are minimized to stay inside the free tier.
- All provider access sits behind `lib/flightProvider.ts`, so swapping providers touches one file.
- Fares are normalized into the app's own shape at the boundary. The rest of the app never sees raw API JSON.

## Build phases

- **Phase 0, Setup** ✅ Next.js + TS, SQLite + schema, `.env.local`, provider returns mock data.
- **Phase 1, Real fetch:** implement the real Skyscanner call inside `flightProvider.ts`, then persist real fares.
- **Phase 2, Dashboard:** fare calendar, price-trend chart, cheapest-now summary.
- **Phase 3, oneworld:** oneworld toggle across the dashboard.
- **Phase 4, Automate:** scheduled fetch so history accumulates unattended.
