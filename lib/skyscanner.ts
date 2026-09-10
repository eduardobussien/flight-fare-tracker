/**
 * Thin, typed HTTP client for the Sky Scrapper (RapidAPI) flight API.
 *
 * This module is *transport only*: it knows the endpoints, headers, query
 * params, and the raw response shapes - it does NOT normalize into the app's
 * `Fare` types. Normalization lives behind the provider boundary in
 * `lib/flightProvider.ts`, so the rest of the app never sees this raw JSON
 * (bible §4/§12). Server-side only (reads the API key).
 *
 * Only the response fields we actually consume are typed; the API returns much
 * more. Retry/backoff and per-run quota enforcement are layered on in Step 4;
 * this file does a single attempt per call with a timeout.
 */
import {
  ADULTS,
  CABIN_CLASS,
  COUNTRY_CODE,
  DEFAULT_CURRENCY,
  MARKET,
  RAPIDAPI_HOST,
  RAPIDAPI_KEY,
  REQUEST_TIMEOUT_MS,
  SEARCH_LOCALE,
  SKYSCANNER_BASE_URL,
  hasApiKey,
} from "./config";

/** Raised for any non-2xx response, timeout, or malformed payload. */
export class SkyscannerError extends Error {
  constructor(
    message: string,
    readonly status?: number,
    readonly body?: string,
  ) {
    super(message);
    this.name = "SkyscannerError";
  }
}

// --- Raw response shapes (partial - only what we read) ----------------------

/** One place (airport/city) from the airport-search endpoint. */
export interface SkyPlace {
  skyId: string;
  entityId: string;
  presentation?: {
    title?: string;
    suggestionTitle?: string;
    subtitle?: string;
  };
  navigation?: {
    entityType?: string; // "AIRPORT" | "CITY" | ...
    localizedName?: string;
  };
}

export interface SearchAirportResponse {
  status: boolean;
  data?: SkyPlace[];
}

/** A carrier reference inside a leg. `alternateId` is the 2-letter IATA code. */
export interface SkyCarrier {
  id?: number;
  alternateId?: string;
  name?: string;
  logoUrl?: string;
}

export interface SkyLeg {
  origin?: { id?: string; displayCode?: string; name?: string };
  destination?: { id?: string; displayCode?: string; name?: string };
  departure?: string; // ISO datetime
  arrival?: string; // ISO datetime
  durationInMinutes?: number;
  stopCount?: number;
  carriers?: {
    marketing?: SkyCarrier[];
    operating?: SkyCarrier[];
  };
}

export interface SkyItinerary {
  id?: string;
  price?: { raw?: number; formatted?: string };
  legs?: SkyLeg[];
}

export interface SearchFlightsResponse {
  status: boolean;
  data?: {
    itineraries?: SkyItinerary[];
    context?: { status?: string; totalResults?: number };
  };
}

// --- Core transport ---------------------------------------------------------

type QueryValue = string | number | undefined | null;

/** Single GET against Sky Scrapper with auth headers and a timeout. */
async function skyFetch<T>(
  path: string,
  params: Record<string, QueryValue>,
): Promise<T> {
  if (!hasApiKey()) {
    throw new SkyscannerError(
      "RAPIDAPI_KEY is not set (or is still the placeholder). Add a real key to .env.local.",
    );
  }

  const url = new URL(SKYSCANNER_BASE_URL + path);
  for (const [key, value] of Object.entries(params)) {
    if (value != null && value !== "") url.searchParams.set(key, String(value));
  }

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), REQUEST_TIMEOUT_MS);
  try {
    const res = await fetch(url, {
      headers: {
        "x-rapidapi-key": RAPIDAPI_KEY,
        "x-rapidapi-host": RAPIDAPI_HOST,
      },
      signal: controller.signal,
    });

    const text = await res.text();
    if (!res.ok) {
      throw new SkyscannerError(
        `Sky Scrapper ${path} failed with HTTP ${res.status}`,
        res.status,
        text.slice(0, 500),
      );
    }

    try {
      return JSON.parse(text) as T;
    } catch {
      throw new SkyscannerError(
        `Sky Scrapper ${path} returned non-JSON body`,
        res.status,
        text.slice(0, 500),
      );
    }
  } catch (err) {
    if (err instanceof SkyscannerError) throw err;
    if (err instanceof Error && err.name === "AbortError") {
      throw new SkyscannerError(
        `Sky Scrapper ${path} timed out after ${REQUEST_TIMEOUT_MS}ms`,
      );
    }
    throw new SkyscannerError(
      `Sky Scrapper ${path} request error: ${(err as Error).message}`,
    );
  } finally {
    clearTimeout(timer);
  }
}

// --- Endpoints --------------------------------------------------------------

/**
 * Resolve an airport/city keyword (an IATA code works well) to Sky Scrapper's
 * own `skyId` + `entityId`, which the flight search requires. One quota call.
 */
export function searchAirport(query: string): Promise<SearchAirportResponse> {
  return skyFetch<SearchAirportResponse>("/api/v1/flights/searchAirport", {
    query,
    locale: SEARCH_LOCALE,
  });
}

/** Params for a flight search. Origin/destination use Sky Scrapper ids. */
export interface SearchFlightsParams {
  originSkyId: string;
  destinationSkyId: string;
  originEntityId: string;
  destinationEntityId: string;
  date: string; // YYYY-MM-DD (outbound)
  returnDate?: string; // YYYY-MM-DD (omit for one-way)
  adults?: number;
  currency?: string;
  market?: string;
  countryCode?: string;
  cabinClass?: string;
}

/**
 * Search flights for a resolved origin/destination pair. Round trip when
 * `returnDate` is supplied. Search-shaping params default from `lib/config.ts`.
 * One quota call.
 */
export function searchFlights(
  p: SearchFlightsParams,
): Promise<SearchFlightsResponse> {
  return skyFetch<SearchFlightsResponse>("/api/v1/flights/searchFlights", {
    originSkyId: p.originSkyId,
    destinationSkyId: p.destinationSkyId,
    originEntityId: p.originEntityId,
    destinationEntityId: p.destinationEntityId,
    date: p.date,
    returnDate: p.returnDate,
    adults: p.adults ?? ADULTS,
    currency: p.currency ?? DEFAULT_CURRENCY,
    market: p.market ?? MARKET,
    countryCode: p.countryCode ?? COUNTRY_CODE,
    cabinClass: p.cabinClass ?? CABIN_CLASS,
  });
}
