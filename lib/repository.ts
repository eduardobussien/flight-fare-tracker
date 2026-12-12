/**
 * The query layer - every read/write of routes, fares, and airports goes
 * through here. The rest of the app calls these functions and speaks only in
 * the app's normalized shapes (`lib/types.ts`); no SQL leaks past this file.
 * A Postgres swap would reimplement this module against the new driver and
 * nothing else would change.
 */
import { getDb, rowToAirport, rowToFare, rowToRoute } from "./db";
import type {
  Airport,
  AirportRow,
  Fare,
  FareInput,
  FareRow,
  PricePoint,
  Route,
  RouteRow,
} from "./types";

// --- Routes ---------------------------------------------------------------

/** Insert a route if the (origin, destination) pair is new; returns its id. */
export function upsertRoute(origin: string, destination: string, active = true): number {
  const db = getDb();
  db.prepare(
    `INSERT INTO routes (origin, destination, active)
     VALUES (?, ?, ?)
     ON CONFLICT(origin, destination) DO UPDATE SET active = excluded.active`,
  ).run(origin, destination, active ? 1 : 0);
  const row = db
    .prepare(`SELECT id FROM routes WHERE origin = ? AND destination = ?`)
    .get(origin, destination) as { id: number };
  return row.id;
}

/** All routes, or only active ones when `activeOnly` is set. */
export function getRoutes(activeOnly = false): Route[] {
  const db = getDb();
  const sql = activeOnly
    ? `SELECT * FROM routes WHERE active = 1 ORDER BY origin, destination`
    : `SELECT * FROM routes ORDER BY origin, destination`;
  return (db.prepare(sql).all() as RouteRow[]).map(rowToRoute);
}

export function getRoute(id: number): Route | null {
  const db = getDb();
  const row = db.prepare(`SELECT * FROM routes WHERE id = ?`).get(id) as
    | RouteRow
    | undefined;
  return row ? rowToRoute(row) : null;
}

// --- Fares ----------------------------------------------------------------

/** Insert a single normalized fare; returns the new row id. */
export function insertFare(fare: FareInput): number {
  const db = getDb();
  const info = db
    .prepare(
      `INSERT INTO fares
        (route_id, price, currency, marketing_carrier, operating_carrier,
         is_oneworld, departure_date, return_date, fetched_at)
       VALUES
        (@route_id, @price, @currency, @marketing_carrier, @operating_carrier,
         @is_oneworld, @departure_date, @return_date, @fetched_at)`,
    )
    .run({
      route_id: fare.routeId,
      price: fare.price,
      currency: fare.currency,
      marketing_carrier: fare.marketingCarrier,
      operating_carrier: fare.operatingCarrier,
      is_oneworld: fare.isOneworld ? 1 : 0,
      departure_date: fare.departureDate,
      return_date: fare.returnDate,
      fetched_at: fare.fetchedAt,
    });
  return Number(info.lastInsertRowid);
}

/** Insert many fares in one transaction; returns how many were inserted. */
export function insertFares(fares: FareInput[]): number {
  const db = getDb();
  const insertOne = db.prepare(
    `INSERT INTO fares
      (route_id, price, currency, marketing_carrier, operating_carrier,
       is_oneworld, departure_date, return_date, fetched_at)
     VALUES
      (@route_id, @price, @currency, @marketing_carrier, @operating_carrier,
       @is_oneworld, @departure_date, @return_date, @fetched_at)`,
  );
  const run = db.transaction((rows: FareInput[]) => {
    for (const f of rows) {
      insertOne.run({
        route_id: f.routeId,
        price: f.price,
        currency: f.currency,
        marketing_carrier: f.marketingCarrier,
        operating_carrier: f.operatingCarrier,
        is_oneworld: f.isOneworld ? 1 : 0,
        departure_date: f.departureDate,
        return_date: f.returnDate,
        fetched_at: f.fetchedAt,
      });
    }
  });
  run(fares);
  return fares.length;
}

/** Fares for a route, newest fetch first. `oneworldOnly` applies the toggle. */
export function getFaresForRoute(
  routeId: number,
  opts: { oneworldOnly?: boolean } = {},
): Fare[] {
  const db = getDb();
  const sql = `SELECT * FROM fares
               WHERE route_id = ?${opts.oneworldOnly ? " AND is_oneworld = 1" : ""}
               ORDER BY fetched_at DESC, price ASC`;
  return (db.prepare(sql).all(routeId) as FareRow[]).map(rowToFare);
}

/** Total number of fare rows (handy for the Phase 0 checkpoint). */
export function countFares(): number {
  const db = getDb();
  const { n } = db.prepare(`SELECT COUNT(*) AS n FROM fares`).get() as { n: number };
  return n;
}

// --- Dashboard read models (Phase 2) --------------------------------------

/**
 * The cheapest fare from a route's most recent fetch, or null. Only the latest
 * fetch counts: an older, lower price has probably gone by now.
 */
export function getCheapestFareForRoute(
  routeId: number,
  opts: { oneworldOnly?: boolean } = {},
): Fare | null {
  const db = getDb();
  const sql = `SELECT * FROM fares
               WHERE route_id = ?
                 AND fetched_at = (SELECT MAX(fetched_at) FROM fares WHERE route_id = ?)
                 ${opts.oneworldOnly ? "AND is_oneworld = 1" : ""}
               ORDER BY price ASC
               LIMIT 1`;
  const row = db.prepare(sql).get(routeId, routeId) as FareRow | undefined;
  return row ? rowToFare(row) : null;
}

/**
 * Fares from a route's most recent fetch only (newest snapshot), cheapest
 * first. This is the right basis for the fare calendar - it avoids mixing
 * prices captured on different days.
 */
export function getLatestFaresForRoute(
  routeId: number,
  opts: { oneworldOnly?: boolean } = {},
): Fare[] {
  const db = getDb();
  const sql = `SELECT * FROM fares
               WHERE route_id = ?
                 AND fetched_at = (SELECT MAX(fetched_at) FROM fares WHERE route_id = ?)
                 ${opts.oneworldOnly ? "AND is_oneworld = 1" : ""}
               ORDER BY departure_date ASC, price ASC`;
  return (db.prepare(sql).all(routeId, routeId) as FareRow[]).map(rowToFare);
}

/**
 * Price history for a route: the cheapest fare captured at each fetch, oldest
 * first. Each row is one point on the trend line. `oneworldOnly` applies the
 * toggle so the trend reflects only creditable fares when asked.
 */
export function getPriceHistoryForRoute(
  routeId: number,
  opts: { oneworldOnly?: boolean } = {},
): PricePoint[] {
  const db = getDb();
  const sql = `SELECT fetched_at AS fetchedAt, MIN(price) AS price, currency
               FROM fares
               WHERE route_id = ?${opts.oneworldOnly ? " AND is_oneworld = 1" : ""}
               GROUP BY fetched_at
               ORDER BY fetched_at ASC`;
  return db.prepare(sql).all(routeId) as PricePoint[];
}

// --- Airports -------------------------------------------------------------

export function upsertAirport(a: Airport): void {
  const db = getDb();
  db.prepare(
    `INSERT INTO airports (code, name, lat, lng, drive_minutes_from_cdc, sky_id, entity_id)
     VALUES (@code, @name, @lat, @lng, @drive_minutes_from_cdc, @sky_id, @entity_id)
     ON CONFLICT(code) DO UPDATE SET
       name = excluded.name,
       lat = excluded.lat,
       lng = excluded.lng,
       drive_minutes_from_cdc = excluded.drive_minutes_from_cdc,
       sky_id = excluded.sky_id,
       entity_id = excluded.entity_id`,
  ).run({
    code: a.code,
    name: a.name,
    lat: a.lat,
    lng: a.lng,
    drive_minutes_from_cdc: a.driveMinutesFromCdc,
    sky_id: a.skyId,
    entity_id: a.entityId,
  });
}

export function getAirports(): Airport[] {
  const db = getDb();
  return (db.prepare(`SELECT * FROM airports ORDER BY code`).all() as AirportRow[]).map(
    rowToAirport,
  );
}

/** A single airport by IATA code, or null. Used to look up its Sky Scrapper ids. */
export function getAirportByCode(code: string): Airport | null {
  const db = getDb();
  const row = db.prepare(`SELECT * FROM airports WHERE code = ?`).get(code) as
    | AirportRow
    | undefined;
  return row ? rowToAirport(row) : null;
}
