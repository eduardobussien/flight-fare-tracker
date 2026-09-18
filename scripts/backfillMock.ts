/**
 * Backfill synthetic price *history* so the Phase 2 trend chart has something
 * to plot. A single `fetch:mock` run is one point per route; this writes fares
 * stamped once per day across the past N days, each nudged by a gentle
 * deterministic wave so the trend line actually moves.
 *
 *   npm run backfill:mock            # 14 days (default)
 *   BACKFILL_DAYS=30 npm run backfill:mock
 *
 * Mock-only by design: it refuses to run against a live provider so it can
 * never spend real API quota. It ADDS rows (never deletes), so re-running
 * simply layers in more history.
 */
import { getRoutes, insertFares, countFares } from "../lib/repository";
import { searchFares, isMockMode } from "../lib/flightProvider";
import type { DateRange, FareInput } from "../lib/types";

const DAYS = Math.max(1, Math.floor(Number(process.env.BACKFILL_DAYS ?? 14)));

/** Same default window as the mock fetch job: a round trip ~2 months out. */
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

/** Small stable per-route phase offset so routes don't all wave in lockstep. */
function routePhase(origin: string, destination: string): number {
  const s = `${origin}-${destination}`;
  let h = 0;
  for (let i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) % 997;
  return h / 997; // [0,1)
}

async function main() {
  if (!isMockMode()) {
    console.error(
      "backfill:mock refuses to run in LIVE mode (it would burn API quota). " +
        "Unset FLIGHT_PROVIDER_MODE=live and try again.",
    );
    process.exit(1);
  }

  const routes = getRoutes(true); // active only
  if (routes.length === 0) {
    console.warn("No active routes found. Run `npm run db:seed` first.");
    return;
  }

  const range = defaultDateRange();
  const before = countFares();
  let inserted = 0;

  for (const route of routes) {
    const base = await searchFares(route, range); // realistic carriers/prices
    const phase = routePhase(route.origin, route.destination) * Math.PI * 2;

    // Oldest day first so timestamps ascend naturally.
    for (let d = DAYS - 1; d >= 0; d--) {
      const when = new Date();
      when.setUTCDate(when.getUTCDate() - d);
      when.setUTCHours(12, 0, 0, 0); // one clean point per day
      const fetchedAt = when.toISOString();

      // Gentle wave, ~±18%, deterministic per day/route.
      const factor = 1 + 0.18 * Math.sin(d / 2.5 + phase);
      const rows: FareInput[] = base.map((f) => ({
        ...f,
        price: Math.max(1, Math.round(f.price * factor)),
        fetchedAt,
      }));
      inserted += insertFares(rows);
    }
  }

  const after = countFares();
  console.log(
    `Backfilled ${DAYS} days × ${routes.length} routes: inserted ${inserted} fares. ` +
      `Total fares in DB: ${before} → ${after}.`,
  );
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
