/**
 * Central runtime configuration for the live flight provider (Phase 1+).
 *
 * Everything here is read from the environment with sensible defaults, so the
 * live provider is a *config* change, not a code edit (bible §4). Secrets
 * (the RapidAPI key) live only in `.env.local` and are read server-side only -
 * this module must never be imported from a Client Component.
 *
 * Fares are priced in USD by default (FLIGHT_CURRENCY to change it). The
 * market/locale/cabin settings and EUR_USD_RATE below belong to the old Sky
 * Scrapper attempt and are unused; they go when that code is removed.
 */

/** Parse a numeric env var, falling back when unset or not a finite number. */
function numFromEnv(name: string, fallback: number): number {
  const raw = process.env[name];
  if (raw == null || raw.trim() === "") return fallback;
  const n = Number(raw);
  return Number.isFinite(n) ? n : fallback;
}

// --- Provider mode -----------------------------------------------------------

/** True when FLIGHT_PROVIDER_MODE is "live" (real fares). Anything else is mock. */
export const LIVE_MODE = (process.env.FLIGHT_PROVIDER_MODE ?? "").trim().toLowerCase() === "live";

// --- Sky Scrapper (RapidAPI) endpoint + auth --------------------------------

/** RapidAPI key. Empty string when unset; callers should check `hasApiKey()`. */
export const RAPIDAPI_KEY = process.env.RAPIDAPI_KEY ?? "";

/** RapidAPI host header value for the Sky Scrapper listing. */
export const RAPIDAPI_HOST = "sky-scrapper.p.rapidapi.com";

/** Base URL for all Sky Scrapper calls. */
export const SKYSCANNER_BASE_URL = `https://${RAPIDAPI_HOST}`;

/** True when a non-placeholder key is present. `"placeholder"` counts as unset. */
export function hasApiKey(): boolean {
  return RAPIDAPI_KEY.length > 0 && RAPIDAPI_KEY !== "placeholder";
}

// --- Search defaults (all overridable via env) ------------------------------

/** Currency for fares, e.g. "USD" or "EUR". Pick one and stay with it: saved prices aren't converted. */
export const DEFAULT_CURRENCY = (process.env.FLIGHT_CURRENCY || "USD").toUpperCase();

/** Market locale for pricing/availability (Spanish market by default). */
export const MARKET = process.env.FLIGHT_MARKET ?? "es-ES";

/** Country code paired with the market. */
export const COUNTRY_CODE = process.env.FLIGHT_COUNTRY ?? "ES";

/** Locale used for the airport-search (place-resolution) endpoint. */
export const SEARCH_LOCALE = process.env.FLIGHT_LOCALE ?? "en-US";

/** Passengers per search. */
export const ADULTS = numFromEnv("FLIGHT_ADULTS", 1);

/** Cabin class for searches. */
export const CABIN_CLASS = process.env.FLIGHT_CABIN ?? "economy";

/**
 * Approximate EUR→USD rate for the *secondary* USD display only. Not a live
 * FX feed - clearly an estimate. Override via env when it drifts too far.
 */
export const EUR_USD_RATE = numFromEnv("EUR_USD_RATE", 1.08);

// --- HTTP / quota safety ----------------------------------------------------

/** Per-request timeout (ms) before the HTTP call is aborted. */
export const REQUEST_TIMEOUT_MS = numFromEnv("FLIGHT_HTTP_TIMEOUT_MS", 15000);

/**
 * Hard cap on API calls per fetch run, so a loop bug can't burn the whole
 * monthly free-tier quota (~100 calls). Enforced by the fetch job in Phase 1
 * Step 4; defined here so the limit lives with the rest of the config.
 */
export const MAX_API_CALLS_PER_RUN = numFromEnv("FLIGHT_MAX_CALLS_PER_RUN", 20);
