/**
 * The app's own normalized shapes.
 *
 * Everything past the provider boundary speaks in these types - the rest of the
 * app never sees raw API JSON (see the constraint in the project bible). Row
 * types mirror the SQLite columns; the `*Input` types are what we insert.
 */

/** A tracked origin→destination pair. */
export interface Route {
  id: number;
  origin: string; // IATA code, e.g. 'LAS'
  destination: string; // IATA code, e.g. 'LPA'
  active: boolean;
}

/**
 * A normalized fare quote. This is the shape `flightProvider.searchFares`
 * returns and (minus the DB-assigned id) the shape we persist.
 */
export interface Fare {
  id: number;
  routeId: number;
  price: number;
  currency: string;
  marketingCarrier: string | null;
  operatingCarrier: string | null;
  isOneworld: boolean;
  departureDate: string | null; // ISO date, e.g. '2026-11-14'
  returnDate: string | null; // ISO date or null for one-way
  fetchedAt: string; // ISO timestamp of the fetch
}

/** A fare as produced by the provider, before it's assigned a DB id. */
export type FareInput = Omit<Fare, "id">;

/** Airport metadata for the drive-time stretch feature. */
export interface Airport {
  code: string; // 'LAS'
  name: string | null;
  lat: number | null;
  lng: number | null;
  driveMinutesFromCdc: number | null;
  skyId: string | null; // Sky Scrapper skyId, resolved once (Phase 1)
  entityId: string | null; // Sky Scrapper entityId, resolved once (Phase 1)
}

/** A date window to search within. Dates are ISO (YYYY-MM-DD). */
export interface DateRange {
  departureDate: string;
  returnDate?: string | null;
}

/**
 * One point on a route's price-trend line: the cheapest fare seen at a given
 * fetch. Powers the Phase 2 trend chart.
 */
export interface PricePoint {
  fetchedAt: string; // ISO timestamp of the fetch
  price: number; // cheapest fare (in that fetch) for the route
  currency: string;
}

// --- Raw DB row shapes (snake_case, as stored) ---

export interface RouteRow {
  id: number;
  origin: string;
  destination: string;
  active: number;
}

export interface FareRow {
  id: number;
  route_id: number;
  price: number;
  currency: string;
  marketing_carrier: string | null;
  operating_carrier: string | null;
  is_oneworld: number;
  departure_date: string | null;
  return_date: string | null;
  fetched_at: string;
}

export interface AirportRow {
  code: string;
  name: string | null;
  lat: number | null;
  lng: number | null;
  drive_minutes_from_cdc: number | null;
  sky_id: string | null;
  entity_id: string | null;
}
