/**
 * Seed the database with routes and airport metadata.
 *
 *   npm run db:seed
 *
 * Idempotent - safe to run repeatedly. Upserts each origin×destination route
 * and each airport. Does NOT insert fares (use `npm run fetch:mock` for that).
 */
import { AIRPORTS, seedRoutePairs } from "../lib/seedData";
import { getRoutes, upsertAirport, upsertRoute } from "../lib/repository";
import { DB_PATH } from "../lib/db";

function main() {
  console.log(`Seeding database at: ${DB_PATH}`);

  const pairs = seedRoutePairs();
  for (const { origin, destination } of pairs) {
    const id = upsertRoute(origin, destination, true);
    console.log(`  route #${id}  ${origin} → ${destination}`);
  }

  for (const airport of AIRPORTS) {
    upsertAirport(airport);
    console.log(`  airport ${airport.code}  ${airport.name ?? ""}`);
  }

  const routes = getRoutes();
  console.log(
    `\nDone. ${routes.length} routes and ${AIRPORTS.length} airports in the DB.`,
  );
}

main();
