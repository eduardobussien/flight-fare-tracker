/**
 * Get fares for every active route and save them.
 *
 *   npm run fetch
 *
 * Follows FLIGHT_PROVIDER_MODE in `.env.local`: "mock" (default) makes up
 * fares with no network; "live" gets real cached prices from Travelpayouts,
 * one request per route, at most FLIGHT_MAX_CALLS_PER_RUN. Running it on
 * different days is what builds up the price trend.
 */
import { LIVE_MODE, MAX_API_CALLS_PER_RUN } from "../lib/config";
import { DB_PATH } from "../lib/db";
import { runFetchJob } from "../lib/fetchJob";
import { searchFares } from "../lib/flightProvider";
import { countFares, getRoutes, insertFares } from "../lib/repository";
import type { DateRange } from "../lib/types";

/** A round trip roughly two months out, for the mock provider. */
function defaultDateRange(): DateRange {
  const dep = new Date();
  dep.setUTCDate(dep.getUTCDate() + 60);
  const ret = new Date(dep);
  ret.setUTCDate(ret.getUTCDate() + 10);
  return {
    departureDate: dep.toISOString().slice(0, 10),
    returnDate: ret.toISOString().slice(0, 10),
  };
}

async function main() {
  console.log(`Fetching ${LIVE_MODE ? "REAL" : "MOCK"} fares into: ${DB_PATH}`);
  const routes = getRoutes(true); // active only
  if (routes.length === 0) {
    console.warn("No active routes found. Run `npm run db:seed` first.");
    process.exitCode = 1;
    return;
  }

  const range = defaultDateRange();
  const { inserted, failed, skipped } = await runFetchJob({
    routes,
    search: (route) => searchFares(route, range),
    save: insertFares,
    maxRoutes: LIVE_MODE ? MAX_API_CALLS_PER_RUN : undefined,
    log: console.log,
  });

  console.log(`\nDone. Saved ${inserted} fares this run; ${countFares()} in the database.`);
  if (skipped.length > 0) {
    console.warn(
      `${skipped.length} routes NOT fetched (limit of ${MAX_API_CALLS_PER_RUN} per run, or too many failures): ` +
        skipped.map((r) => `${r.origin}→${r.destination}`).join(", "),
    );
  }
  if (failed.length > 0) {
    console.error(`${failed.length} routes failed (see above).`);
    process.exitCode = 1;
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
