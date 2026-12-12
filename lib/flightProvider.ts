/**
 * The flight-provider boundary.
 *
 * ALL provider access goes through this one module (bible §4/§12). It exposes
 * app-shaped functions that return normalized `Fare[]`; the rest of the app
 * never sees raw API JSON.
 *
 * Two modes, chosen by FLIGHT_PROVIDER_MODE in `.env.local`:
 *   - mock (default): made-up, repeatable fares. No network, no token.
 *   - live: real cached prices from Travelpayouts (see `travelpayouts.ts`).
 */
import { DEFAULT_CURRENCY, LIVE_MODE } from "./config";
import { isOneworldFare } from "./oneworld";
import { fetchCheapestRoundTrips, type FetchOptions } from "./travelpayouts";
import type { DateRange, FareInput, Route } from "./types";

/**
 * A small, realistic-ish pool of carriers per region so mock fares look
 * plausible and exercise the oneworld flag both ways. Codes are IATA airline
 * codes; some are oneworld (AA/BA/IB/AY/QR etc.), some are not (DL/UA/WN/U2).
 */
const CARRIER_POOL = [
  { marketing: "IB", operating: "IB" }, // Iberia - oneworld
  { marketing: "BA", operating: "IB" }, // BA marketed, IB operated - oneworld
  { marketing: "AA", operating: "AA" }, // American - oneworld
  { marketing: "AY", operating: "AY" }, // Finnair - oneworld
  { marketing: "DL", operating: "DL" }, // Delta - not oneworld
  { marketing: "UA", operating: "UA" }, // United - not oneworld
  { marketing: "WN", operating: "WN" }, // Southwest - not oneworld
  { marketing: "U2", operating: "U2" }, // easyJet - not oneworld
];

/** Deterministic pseudo-random in [0,1) from a string seed (stable mocks). */
function seededUnit(seed: string): number {
  let h = 2166136261;
  for (let i = 0; i < seed.length; i++) {
    h ^= seed.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  // Map to [0,1)
  return ((h >>> 0) % 100000) / 100000;
}

/** Add `days` to an ISO date (YYYY-MM-DD) and return a new ISO date. */
function addDays(isoDate: string, days: number): string {
  const d = new Date(isoDate + "T00:00:00Z");
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
}

/**
 * Generate mock fares for a route across a small spread of departure dates
 * around the requested range. Prices are seeded by route + date so repeated
 * calls on the same day are stable, but a different `fetched_at` each run means
 * price *history* still accumulates realistically.
 */
function searchFaresMock(route: Route, dateRange: DateRange): FareInput[] {
  const fetchedAt = new Date().toISOString();
  const fares: FareInput[] = [];

  // A few candidate departure dates: the requested one and the next few days.
  const dayOffsets = [0, 2, 4, 7];

  for (const offset of dayOffsets) {
    const departureDate = addDays(dateRange.departureDate, offset);
    const returnDate =
      dateRange.returnDate != null
        ? addDays(dateRange.returnDate, offset)
        : null;

    // Pick 2 carriers per date so each date has a couple of options.
    const seedBase = `${route.origin}-${route.destination}-${departureDate}`;
    const pick1 = Math.floor(seededUnit(seedBase + "a") * CARRIER_POOL.length);
    const pick2 = Math.floor(seededUnit(seedBase + "b") * CARRIER_POOL.length);

    for (const idx of [pick1, pick2]) {
      const carrier = CARRIER_POOL[idx];
      // Base price 220 to 780 seeded by route+date+carrier, rounded to the dollar.
      const priceSeed = seededUnit(seedBase + carrier.marketing);
      const price = Math.round(220 + priceSeed * 560);

      fares.push({
        routeId: route.id,
        price,
        currency: "USD",
        marketingCarrier: carrier.marketing,
        operatingCarrier: carrier.operating,
        // Compute the oneworld flag at ingest, from the carrier codes.
        isOneworld: isOneworldFare(carrier.marketing, carrier.operating),
        departureDate,
        returnDate,
        fetchedAt,
      });
    }
  }

  return fares;
}

/**
 * Real fares for one route: the cheapest cached round trip per airline, for
 * any dates. The free data only holds trips people searched recently, so
 * asking for exact dates would usually find nothing. One API request.
 */
export async function searchFaresLive(
  route: Route,
  options: FetchOptions = {}, // swappable in tests
): Promise<FareInput[]> {
  const deals = await fetchCheapestRoundTrips(
    { origin: route.origin, destination: route.destination, currency: DEFAULT_CURRENCY },
    options,
  );
  // Match fares to the route we asked about, not the deal's own codes: the API
  // answers with city codes (LON) even when asked for an airport (LHR).
  return deals.map((deal) => ({
    routeId: route.id,
    price: deal.price,
    currency: deal.currency,
    marketingCarrier: deal.marketingCarrier,
    operatingCarrier: deal.operatingCarrier,
    isOneworld: deal.isOneworld,
    departureDate: deal.departureDate,
    returnDate: deal.returnDate,
    fetchedAt: deal.fetchedAt,
  }));
}

/**
 * Public boundary: search fares for a route within a date range and get back
 * normalized `FareInput[]`. Live mode ignores the dates (see above).
 */
export async function searchFares(
  route: Route,
  dateRange: DateRange,
): Promise<FareInput[]> {
  return LIVE_MODE ? searchFaresLive(route) : searchFaresMock(route, dateRange);
}

/** Whether the provider is currently returning mock data. */
export function isMockMode(): boolean {
  return !LIVE_MODE;
}
