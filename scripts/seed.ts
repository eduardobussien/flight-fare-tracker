/**
 * Seed the database with the routes and airports to track.
 *
 *   npm run db:seed
 *
 * Reads the airport list from FLIGHT_ORIGINS / FLIGHT_DESTINATIONS in
 * `.env.local` (examples are used when they're empty; see lib/seedData.ts).
 * Every origin × destination becomes an active route. Routes from an earlier
 * list that are no longer in it are switched OFF, not deleted, so their price
 * history is kept and comes back if you add them again.
 *
 * Idempotent - safe to run repeatedly. Does NOT insert fares (use
 * `npm run fetch:mock` for that).
 */
import { configuredDestinations, configuredOrigins, seedAirports, seedRoutePairs } from "../lib/seedData";
import { getRoutes, upsertAirport, upsertRoute } from "../lib/repository";
import { DB_PATH } from "../lib/db";

function main() {
  console.log(`Seeding database at: ${DB_PATH}`);
  const origins = configuredOrigins();
  const destinations = configuredDestinations();
  console.log(`  from: ${origins.join(", ")}`);
  console.log(`  to:   ${destinations.join(", ")}\n`);

  const pairs = seedRoutePairs(origins, destinations);
  const wanted = new Set(pairs.map((p) => `${p.origin}-${p.destination}`));
  for (const { origin, destination } of pairs) {
    const id = upsertRoute(origin, destination, true);
    console.log(`  route #${id}  ${origin} → ${destination}`);
  }

  // Switch off routes from an earlier list (history is kept).
  for (const route of getRoutes()) {
    if (route.active && !wanted.has(`${route.origin}-${route.destination}`)) {
      upsertRoute(route.origin, route.destination, false);
      console.log(`  switched off  ${route.origin} → ${route.destination} (not in the list any more)`);
    }
  }

  const airports = seedAirports(origins, destinations);
  for (const airport of airports) {
    upsertAirport(airport);
  }

  console.log(
    `\nDone. ${getRoutes(true).length} active routes, ${airports.length} airports in the list.`,
  );
}

main();
