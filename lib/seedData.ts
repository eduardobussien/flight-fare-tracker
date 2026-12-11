/**
 * Which airports to track: the one place to change what the web app follows.
 *
 * Origins and destinations are a *setting*, not code. Set them in `.env.local`
 * (git-ignored) as comma-separated IATA airport codes:
 *
 *   FLIGHT_ORIGINS=LAS,JFK,LAX
 *   FLIGHT_DESTINATIONS=MIA,ORD,SEA,CUN,LHR
 *
 * Every origin × destination pair becomes a tracked route. When a setting is
 * empty or missing, the example defaults below are used, so a fresh clone
 * works straight away. Then run `npm run db:seed` to apply the list.
 */
import type { Airport } from "./types";

/** Example origins for a fresh clone: three big, well-served airports. */
export const DEFAULT_ORIGINS = ["LAS", "JFK", "LAX"] as const;

/**
 * Example destinations: popular routes (so the free cached price data has
 * fares), several served by oneworld airlines (so the oneworld badges show).
 */
export const DEFAULT_DESTINATIONS = ["MIA", "ORD", "SEA", "CUN", "LHR"] as const;

/**
 * Friendly names for common airports. Any code not listed here is simply
 * shown as its code, so you can track any airport without editing this.
 */
export const AIRPORT_NAMES: Record<string, string> = {
  ATL: "Atlanta",
  BOS: "Boston",
  CDG: "Paris Charles de Gaulle",
  CUN: "Cancún",
  DEN: "Denver",
  DFW: "Dallas/Fort Worth",
  EWR: "Newark",
  HNL: "Honolulu",
  JFK: "New York JFK",
  LAS: "Las Vegas",
  LAX: "Los Angeles",
  LGA: "New York LaGuardia",
  LHR: "London Heathrow",
  MAD: "Madrid",
  MEX: "Mexico City",
  MIA: "Miami",
  ORD: "Chicago O'Hare",
  PHX: "Phoenix",
  SAN: "San Diego",
  SEA: "Seattle",
  SFO: "San Francisco",
  SLC: "Salt Lake City",
  YVR: "Vancouver",
  YYZ: "Toronto",
};

/**
 * Turn a setting like "las, jfk  LAX" into ["LAS", "JFK", "LAX"]: split on
 * commas/spaces, uppercase, drop duplicates. Empty or missing → `fallback`.
 * A code that isn't three letters throws, so a typo can't be silently ignored.
 */
export function parseAirportList(raw: string | undefined, fallback: readonly string[]): string[] {
  const codes = (raw ?? "")
    .split(/[\s,]+/)
    .map((c) => c.trim().toUpperCase())
    .filter((c) => c.length > 0);
  if (codes.length === 0) return [...fallback];
  const bad = codes.filter((c) => !/^[A-Z]{3}$/.test(c));
  if (bad.length > 0) {
    throw new Error(
      `Not airport codes: ${bad.join(", ")}. Use 3-letter IATA codes like LAS, JFK, LAX.`,
    );
  }
  return [...new Set(codes)];
}

/** Origins from FLIGHT_ORIGINS, or the examples. Read at call time. */
export function configuredOrigins(): string[] {
  return parseAirportList(process.env.FLIGHT_ORIGINS, DEFAULT_ORIGINS);
}

/** Destinations from FLIGHT_DESTINATIONS, or the examples. Read at call time. */
export function configuredDestinations(): string[] {
  return parseAirportList(process.env.FLIGHT_DESTINATIONS, DEFAULT_DESTINATIONS);
}

/**
 * The routes to track: every origin × every destination, skipping an airport
 * paired with itself. Returned as plain pairs so the seeder can upsert them.
 */
export function seedRoutePairs(
  origins: readonly string[] = configuredOrigins(),
  destinations: readonly string[] = configuredDestinations(),
): Array<{ origin: string; destination: string }> {
  const pairs: Array<{ origin: string; destination: string }> = [];
  for (const origin of origins) {
    for (const destination of destinations) {
      if (origin !== destination) pairs.push({ origin, destination });
    }
  }
  return pairs;
}

/**
 * Airport rows for every configured airport (origins first), with a friendly
 * name when we know one. Coordinates and drive times are left empty.
 */
export function seedAirports(
  origins: readonly string[] = configuredOrigins(),
  destinations: readonly string[] = configuredDestinations(),
): Airport[] {
  const codes = [...new Set([...origins, ...destinations])];
  return codes.map((code) => ({
    code,
    name: AIRPORT_NAMES[code] ?? null,
    lat: null,
    lng: null,
    driveMinutesFromCdc: null,
    skyId: null,
    entityId: null,
  }));
}

/**
 * The configured airports as a constant, for the old Sky Scrapper resolver
 * script (`scripts/resolveAirports.ts`), which is due to be removed.
 */
export const AIRPORTS: Airport[] = seedAirports();
