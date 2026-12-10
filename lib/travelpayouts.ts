/**
 * Travelpayouts Flight Data API client (Aviasales cached prices).
 *
 * The web counterpart of the iOS app's `TravelpayoutsService.swift`, with the
 * same rules so both apps agree on what a "fare" is:
 *   - round trips only (deals without a return date are dropped),
 *   - the cheapest fare per destination + airline is kept, so a oneworld
 *     option survives even when a budget airline is cheaper,
 *   - destinations are ordered by their cheapest fare, ties by airport code.
 *
 * Two parts:
 *   - `normalizeDeals()` is pure (no network): raw JSON in, clean deals out.
 *     That's what the unit tests exercise, with saved sample responses.
 *   - `fetchCheapestRoundTrips()` makes the HTTP call, then normalizes.
 *
 * Server-side only: it reads TRAVELPAYOUTS_TOKEN from the environment. Never
 * import it from a Client Component ("use client"). It has no `server-only`
 * guard so the plain-Node fetch scripts can use it too (same as `db.ts`).
 *
 * Not wired into the app yet: `flightProvider.ts` still returns mock data.
 */
import { REQUEST_TIMEOUT_MS } from "./config";
import { isOneworldFare } from "./oneworld";
import type { FareInput } from "./types";

const PRICES_FOR_DATES_URL = "https://api.travelpayouts.com/aviasales/v3/prices_for_dates";

/** Placeholder values from `.env.example` that mean "no token set". */
const PLACEHOLDER_TOKENS = new Set(["", "your-travelpayouts-token-here", "your-token-here"]);

/** Something went wrong talking to Travelpayouts. `kind` says what. */
export class TravelpayoutsError extends Error {
  constructor(
    public readonly kind: "missingToken" | "badStatus" | "apiUnsuccessful" | "decoding",
    message: string,
  ) {
    super(message);
    this.name = "TravelpayoutsError";
  }
}

/**
 * One cleaned-up round-trip deal. Everything a `FareInput` needs except the
 * database route id (the caller maps origin/destination to a route), plus two
 * extras the API gives us for free.
 */
export type TravelpayoutsDeal = Omit<FareInput, "routeId"> & {
  origin: string; // IATA code, e.g. 'LAS'
  destination: string; // IATA code, e.g. 'LAX'
  /** Day this price was found (ISO date), from the link's search_date. */
  seenOn: string | null;
  /** Aviasales page to check the current price, or null. */
  checkUrl: string | null;
};

/** The raw response fields we use (the API sends more). */
interface RawDeal {
  origin: string;
  destination: string;
  departure_at?: string | null;
  return_at?: string | null;
  airline?: string | null;
  price: number;
  link?: string | null;
}
interface RawResponse {
  success: boolean;
  currency?: string;
  data?: RawDeal[];
  error?: string;
}

export interface NormalizeOptions {
  /** Currency asked for; used when the response doesn't say. */
  requestedCurrency: string;
  /** Keep only destinations this accepts. Default: keep all. */
  includeDestination?: (iata: string) => boolean;
  /** Timestamp to stamp on every deal (ISO). Default: now. */
  fetchedAt?: string;
}

/**
 * Turn a raw prices_for_dates response (parsed JSON or text) into clean deals.
 * Pure: no network, no clock unless `fetchedAt` is omitted.
 * Throws a TravelpayoutsError for an API error payload or unreadable input.
 */
export function normalizeDeals(raw: unknown, options: NormalizeOptions): TravelpayoutsDeal[] {
  const response = parseResponse(raw);
  if (!response.success) {
    throw new TravelpayoutsError(
      "apiUnsuccessful",
      `Travelpayouts couldn't complete the request${response.error ? `: ${response.error}` : "."}`,
    );
  }

  const include = options.includeDestination ?? (() => true);
  const fetchedAt = options.fetchedAt ?? new Date().toISOString();
  const currency = (response.currency ?? options.requestedCurrency).toUpperCase();

  // Cheapest deal per destination + airline, round trips only.
  const cheapestByKey = new Map<string, RawDeal>();
  for (const deal of response.data ?? []) {
    if (!deal.return_at || !include(deal.destination)) continue;
    const key = `${deal.destination}|${deal.airline ?? "?"}`;
    const existing = cheapestByKey.get(key);
    if (!existing || deal.price < existing.price) cheapestByKey.set(key, deal);
  }

  // Group by destination; order destinations by their cheapest fare, ties by code.
  const byDestination = new Map<string, RawDeal[]>();
  for (const deal of cheapestByKey.values()) {
    const list = byDestination.get(deal.destination) ?? [];
    list.push(deal);
    byDestination.set(deal.destination, list);
  }
  const cheapest = (deals: RawDeal[]) => Math.min(...deals.map((d) => d.price));
  const destinations = [...byDestination.keys()].sort((a, b) => {
    const diff = cheapest(byDestination.get(a)!) - cheapest(byDestination.get(b)!);
    return diff !== 0 ? diff : a.localeCompare(b);
  });

  const result: TravelpayoutsDeal[] = [];
  for (const destination of destinations) {
    const deals = byDestination
      .get(destination)!
      .sort((a, b) => a.price - b.price || (a.airline ?? "").localeCompare(b.airline ?? ""));
    for (const deal of deals) {
      const airline = deal.airline ?? null;
      result.push({
        origin: deal.origin,
        destination,
        price: deal.price,
        currency,
        // The API reports one airline per fare, so it is both marketing and operating.
        marketingCarrier: airline,
        operatingCarrier: airline,
        isOneworld: isOneworldFare(airline, airline),
        // "2026-11-13T08:00:00-08:00" → "2026-11-13": the local calendar date.
        departureDate: deal.departure_at ? deal.departure_at.slice(0, 10) : null,
        returnDate: deal.return_at ? deal.return_at.slice(0, 10) : null,
        fetchedAt,
        seenOn: deal.link ? searchDateFromLink(deal.link) : null,
        checkUrl: deal.link ? `https://www.aviasales.com${deal.link}` : null,
      });
    }
  }
  return result;
}

/**
 * The day a price was found, from the link's `search_date=DDMMYYYY`, as an ISO
 * date ("2026-10-15"). Null when missing or malformed.
 */
export function searchDateFromLink(link: string): string | null {
  let value: string | null;
  try {
    value = new URL(link, "https://x").searchParams.get("search_date");
  } catch {
    return null;
  }
  if (!value || !/^\d{8}$/.test(value)) return null;
  const [day, month, year] = [value.slice(0, 2), value.slice(2, 4), value.slice(4)];
  const date = new Date(`${year}-${month}-${day}T00:00:00Z`);
  // Reject impossible dates like 31/02, which Date silently rolls over.
  if (Number.isNaN(date.getTime()) || date.getUTCDate() !== Number(day)) return null;
  return `${year}-${month}-${day}`;
}

function parseResponse(raw: unknown): RawResponse {
  let value = raw;
  if (typeof raw === "string") {
    try {
      value = JSON.parse(raw);
    } catch {
      throw new TravelpayoutsError("decoding", "Couldn't read the response: not JSON.");
    }
  }
  if (typeof value !== "object" || value === null || typeof (value as RawResponse).success !== "boolean") {
    throw new TravelpayoutsError("decoding", "Couldn't read the response: unexpected shape.");
  }
  return value as RawResponse;
}

// --- Network -----------------------------------------------------------------

export interface FetchParams {
  /** Departure airport, IATA, e.g. 'LAS'. */
  origin: string;
  /** Arrival airport; omit for "cheapest to anywhere". */
  destination?: string;
  /** Currency code, e.g. 'usd' or 'eur'. */
  currency: string;
  /** Departure month 'YYYY-MM' or day 'YYYY-MM-DD'; omit for any date. */
  departureAt?: string;
  /** Return month or day; omit for any date. */
  returnAt?: string;
  /** Max deals to return (the API allows up to 1000). Default 1000. */
  limit?: number;
  includeDestination?: (iata: string) => boolean;
}

export interface FetchOptions {
  /** Default: process.env.TRAVELPAYOUTS_TOKEN, read at call time. */
  token?: string;
  /** Swappable for tests. Default: the global fetch. */
  fetchImpl?: typeof fetch;
  /** Default: REQUEST_TIMEOUT_MS from config (15 s). */
  timeoutMs?: number;
}

/** True when a real (non-placeholder) token is configured. */
export function hasTravelpayoutsToken(token = process.env.TRAVELPAYOUTS_TOKEN): boolean {
  return !PLACEHOLDER_TOKENS.has((token ?? "").trim());
}

/**
 * Cheapest cached round trips out of `origin` (optionally to one destination),
 * normalized. One HTTP request. The token goes in a header, never the URL,
 * so it can't leak into logs or caches.
 */
export async function fetchCheapestRoundTrips(
  params: FetchParams,
  options: FetchOptions = {},
): Promise<TravelpayoutsDeal[]> {
  const token = (options.token ?? process.env.TRAVELPAYOUTS_TOKEN ?? "").trim();
  if (!hasTravelpayoutsToken(token)) {
    throw new TravelpayoutsError(
      "missingToken",
      "No Travelpayouts token set. Add TRAVELPAYOUTS_TOKEN to .env.local.",
    );
  }

  const url = new URL(PRICES_FOR_DATES_URL);
  url.searchParams.set("origin", params.origin);
  if (params.destination) url.searchParams.set("destination", params.destination);
  url.searchParams.set("currency", params.currency.toLowerCase());
  if (params.departureAt) url.searchParams.set("departure_at", params.departureAt);
  if (params.returnAt) url.searchParams.set("return_at", params.returnAt);
  url.searchParams.set("one_way", "false"); // round trips only
  url.searchParams.set("sorting", "price");
  url.searchParams.set("limit", String(params.limit ?? 1000));

  const doFetch = options.fetchImpl ?? fetch;
  const response = await doFetch(url, {
    headers: { "X-Access-Token": token, Accept: "application/json" },
    signal: AbortSignal.timeout(options.timeoutMs ?? REQUEST_TIMEOUT_MS),
  });
  if (!response.ok) {
    throw new TravelpayoutsError("badStatus", `Travelpayouts returned HTTP ${response.status}.`);
  }

  return normalizeDeals(await response.text(), {
    requestedCurrency: params.currency,
    includeDestination: params.includeDestination,
  });
}
