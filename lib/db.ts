/**
 * SQLite connection + schema bootstrap.
 *
 * Server-side only - import this from Server Components, Route Handlers, or the
 * CLI scripts, never from a Client Component. (It's deliberately free of a
 * `server-only` guard so the plain-Node seed/fetch scripts can import it too.)
 * One file holds the driver so a later swap to Postgres touches only here (plus
 * the query layer in `repository.ts`).
 *
 * The DB *is* the cache for this app: the dashboard reads accumulated history
 * from here, and live provider calls only ever write into it.
 */
import Database from "better-sqlite3";
import { existsSync, mkdirSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { LIVE_MODE } from "./config";
import { SCHEMA_SQL } from "./schema";

/**
 * Location of the SQLite file. Overridable via env so tests / alt environments
 * can point elsewhere; defaults to a file in `./data/` under the project root
 * (the process cwd for both `next` and the seed/fetch scripts). Mock and live
 * mode use separate files, so made-up fares never mix with real ones.
 */
export const DB_PATH =
  process.env.FLIGHT_FARE_DB_PATH ??
  resolve(process.cwd(), "data", LIVE_MODE ? "flight-fares-live.db" : "flight-fares.db");

let _db: Database.Database | null = null;

/**
 * Get the shared database connection, creating the file, its parent directory,
 * and the schema on first use. Idempotent and safe to call from anywhere on the
 * server.
 */
export function getDb(): Database.Database {
  if (_db) return _db;

  const dir = dirname(DB_PATH);
  if (!existsSync(dir)) mkdirSync(dir, { recursive: true });

  const db = new Database(DB_PATH);
  // Pragmas: WAL for concurrent reads while the fetch job writes; enforce FKs.
  db.pragma("journal_mode = WAL");
  db.pragma("foreign_keys = ON");

  db.exec(SCHEMA_SQL);
  ensureAirportColumns(db);

  _db = db;
  return _db;
}

/**
 * Lightweight, idempotent migration: add columns that post-date the original
 * schema to a database created before them. `CREATE TABLE IF NOT EXISTS` won't
 * alter an existing table, so a dev DB seeded in Phase 0 would otherwise lack
 * `sky_id`/`entity_id`. Safe to run on every startup.
 */
function ensureAirportColumns(db: Database.Database): void {
  const columns = new Set(
    (db.prepare(`PRAGMA table_info(airports)`).all() as Array<{ name: string }>).map(
      (c) => c.name,
    ),
  );
  if (!columns.has("sky_id")) db.exec(`ALTER TABLE airports ADD COLUMN sky_id TEXT`);
  if (!columns.has("entity_id")) db.exec(`ALTER TABLE airports ADD COLUMN entity_id TEXT`);
}

// --- Row <-> app-shape mappers -------------------------------------------
// Kept here next to the connection so the snake_case/camelCase boundary lives
// in exactly one place.

import type {
  Airport,
  AirportRow,
  Fare,
  FareRow,
  Route,
  RouteRow,
} from "./types";

export function rowToRoute(r: RouteRow): Route {
  return {
    id: r.id,
    origin: r.origin,
    destination: r.destination,
    active: r.active === 1,
  };
}

export function rowToFare(r: FareRow): Fare {
  return {
    id: r.id,
    routeId: r.route_id,
    price: r.price,
    currency: r.currency,
    marketingCarrier: r.marketing_carrier,
    operatingCarrier: r.operating_carrier,
    isOneworld: r.is_oneworld === 1,
    departureDate: r.departure_date,
    returnDate: r.return_date,
    fetchedAt: r.fetched_at,
  };
}

export function rowToAirport(r: AirportRow): Airport {
  return {
    code: r.code,
    name: r.name,
    lat: r.lat,
    lng: r.lng,
    driveMinutesFromCdc: r.drive_minutes_from_cdc,
    skyId: r.sky_id,
    entityId: r.entity_id,
  };
}
