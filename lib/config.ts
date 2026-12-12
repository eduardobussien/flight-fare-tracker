/**
 * Runtime settings, read from the environment (`.env.local`) with defaults, so
 * switching to real fares is a config change, not a code edit. Server-side
 * only: never import this from a Client Component.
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

// --- Fares -------------------------------------------------------------------

/** Currency for fares, e.g. "USD" or "EUR". Pick one and stay with it: saved prices aren't converted. */
export const DEFAULT_CURRENCY = (process.env.FLIGHT_CURRENCY || "USD").toUpperCase();

// --- HTTP / quota safety -----------------------------------------------------

/** Per-request timeout (ms) before the HTTP call is aborted. */
export const REQUEST_TIMEOUT_MS = numFromEnv("FLIGHT_HTTP_TIMEOUT_MS", 15000);

/**
 * Most requests one `npm run fetch` makes (one per route), so a long airport
 * list can't use up the free quota in a single run.
 */
export const MAX_API_CALLS_PER_RUN = numFromEnv("FLIGHT_MAX_CALLS_PER_RUN", 20);
