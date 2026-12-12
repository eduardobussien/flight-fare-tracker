/**
 * The fetch job: look up fares for each route and save them.
 *
 * Kept apart from the script that runs it (`scripts/fetchFares.ts`) so it can
 * be tested without a network or database: the caller passes in how to search
 * and how to save.
 */
import type { FareInput, Route } from "./types";

/** Give up after this many failures in a row (bad token, no internet...). */
const MAX_FAILURES_IN_A_ROW = 3;

export interface FetchJobOptions {
  routes: Route[];
  /** Look up fares for one route (one API call in live mode). */
  search: (route: Route) => Promise<FareInput[]>;
  /** Save fares; returns how many were saved. */
  save: (fares: FareInput[]) => number;
  /** At most this many routes per run, so a long list can't burn the quota. */
  maxRoutes?: number;
  log?: (line: string) => void;
}

export interface FetchJobResult {
  inserted: number;
  /** Routes whose lookup failed. */
  failed: Route[];
  /** Routes never tried: over the limit, or after giving up. */
  skipped: Route[];
}

/** Fetch every route in turn. One route failing doesn't stop the others. */
export async function runFetchJob(options: FetchJobOptions): Promise<FetchJobResult> {
  const { routes, search, save, maxRoutes = Infinity, log = () => {} } = options;
  const result: FetchJobResult = { inserted: 0, failed: [], skipped: [] };
  let failuresInARow = 0;
  let tried = 0;

  for (const route of routes) {
    if (tried >= maxRoutes || failuresInARow >= MAX_FAILURES_IN_A_ROW) {
      result.skipped.push(route);
      continue;
    }
    tried++;
    const name = `${route.origin} → ${route.destination}`;

    let fares: FareInput[];
    try {
      fares = await search(route);
    } catch (error) {
      failuresInARow++;
      result.failed.push(route);
      log(`  ${name}: FAILED - ${error instanceof Error ? error.message : String(error)}`);
      continue;
    }
    failuresInARow = 0;
    const saved = save(fares); // a save problem is a real bug: let it stop the job
    result.inserted += saved;
    log(saved > 0 ? `  ${name}: saved ${saved} ${saved === 1 ? "fare" : "fares"}` : `  ${name}: no prices found`);
  }
  return result;
}
