/**
 * Run the (mock) fetch job: for every active route, call the provider's
 * `searchFares` and persist the results into `fares`.
 *
 *   npm run fetch:mock
 *
 * This is the same logic the scheduled job will run in Phase 4 — kept in a
 * plain module so it's callable from both a script and a scheduler. Running it
 * on different days produces multiple timestamped rows per route (bible MVP
 * checkpoint #2), which is what makes price *trends* visible later.
 */
import { getRoutes, insertFares, countFares } from "../lib/repository";
import { searchFares, isMockMode } from "../lib/flightProvider";
import type { DateRange } from "../lib/types";

/**
 * A default search window. Real routes will vary this; for the mock job we use
 * a round trip roughly two months out so dates look plausible.
 */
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
  console.log(
    `Fetch job starting (provider mode: ${isMockMode() ? "MOCK" : "LIVE"}).`,
  );
  const before = countFares();
  const routes = getRoutes(true); // active only
  if (routes.length === 0) {
    console.warn("No active routes found. Run `npm run db:seed` first.");
    return;
  }

  const range = defaultDateRange();
  let inserted = 0;

  for (const route of routes) {
    const fares = await searchFares(route, range);
    const n = insertFares(fares);
    inserted += n;
    console.log(
      `  ${route.origin} → ${route.destination}: inserted ${n} fares`,
    );
  }

  const after = countFares();
  console.log(
    `\nDone. Inserted ${inserted} fares this run. Total fares in DB: ${before} → ${after}.`,
  );
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
