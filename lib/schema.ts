/**
 * Canonical SQLite schema for the Flight Fare Tracker.
 *
 * This is the single source of truth for the database shape. It mirrors the
 * data model in the project bible exactly. It is applied on startup by
 * `lib/db.ts` (idempotent - `CREATE TABLE IF NOT EXISTS`), so a fresh checkout
 * gets a working database with no separate migration step.
 *
 * Kept deliberately vendor-neutral (plain SQL, no SQLite-only column tricks)
 * so a later swap to Postgres stays trivial - only the driver in `db.ts`
 * would change.
 */
export const SCHEMA_SQL = /* sql */ `
CREATE TABLE IF NOT EXISTS routes (
  id          INTEGER PRIMARY KEY,
  origin      TEXT    NOT NULL,          -- e.g. 'LAS'
  destination TEXT    NOT NULL,          -- e.g. 'LPA'
  active      INTEGER NOT NULL DEFAULT 1, -- 0/1
  UNIQUE (origin, destination)
);

CREATE TABLE IF NOT EXISTS fares (
  id                INTEGER PRIMARY KEY,
  route_id          INTEGER NOT NULL REFERENCES routes(id),
  price             REAL    NOT NULL,
  currency          TEXT    NOT NULL,
  marketing_carrier TEXT,
  operating_carrier TEXT,
  is_oneworld       INTEGER NOT NULL DEFAULT 0, -- 0/1
  departure_date    TEXT,                       -- ISO date of the flight
  return_date       TEXT,                       -- nullable (one-way vs round trip)
  fetched_at        TEXT    NOT NULL            -- ISO timestamp of the fetch
);

-- Optional, for the drive-time "true cost" stretch feature.
CREATE TABLE IF NOT EXISTS airports (
  code                    TEXT PRIMARY KEY, -- 'LAS'
  name                    TEXT,
  lat                     REAL,
  lng                     REAL,
  drive_minutes_from_cdc  INTEGER,
  sky_id                  TEXT,             -- Sky Scrapper skyId, resolved once (Phase 1)
  entity_id               TEXT              -- Sky Scrapper entityId, resolved once (Phase 1)
);

-- Indexes to keep the dashboard's read patterns fast as history grows.
CREATE INDEX IF NOT EXISTS idx_fares_route      ON fares(route_id);
CREATE INDEX IF NOT EXISTS idx_fares_fetched_at ON fares(fetched_at);
CREATE INDEX IF NOT EXISTS idx_fares_oneworld   ON fares(is_oneworld);
`;
