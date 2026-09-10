/**
 * One-off: resolve each seeded airport's IATA code to Sky Scrapper's own
 * `skyId` + `entityId` (which the flight search requires), and print
 * paste-ready values to bake into `lib/seedData.ts`.
 *
 *   npm run resolve:airports
 *
 * Requires a real RAPIDAPI_KEY in `.env.local`. Uses at most one quota call per
 * airport (≤ 6 total). Run it once: after pasting the printed values into
 * seedData and re-seeding, the live fetch never resolves codes again.
 *
 * Tiny regional airports (CDC, SGU) may not resolve to an AIRPORT entry - that
 * is expected and simply means no live fares are available from there.
 */
import { AIRPORTS } from "../lib/seedData";
import { searchAirport, type SkyPlace } from "../lib/skyscanner";
import { hasApiKey } from "../lib/config";

/** Choose the best match for an IATA code from the search results. */
function pickPlace(iata: string, places: SkyPlace[]): SkyPlace | null {
  if (places.length === 0) return null;
  const wanted = iata.toUpperCase();
  // Prefer an AIRPORT entry whose skyId is exactly the IATA code.
  const exact = places.find(
    (p) => p.navigation?.entityType === "AIRPORT" && p.skyId?.toUpperCase() === wanted,
  );
  if (exact) return exact;
  // Otherwise the first AIRPORT entry, else just the top result.
  return places.find((p) => p.navigation?.entityType === "AIRPORT") ?? places[0];
}

async function main() {
  if (!hasApiKey()) {
    console.error(
      "RAPIDAPI_KEY is not set (or still 'placeholder'). Add a real key to .env.local first.",
    );
    process.exit(1);
  }

  const resolved: Array<{ code: string; skyId: string | null; entityId: string | null }> = [];

  for (const airport of AIRPORTS) {
    try {
      const res = await searchAirport(airport.code);
      const place = pickPlace(airport.code, res.data ?? []);
      if (!place) {
        console.warn(`  ${airport.code}: no match found`);
        resolved.push({ code: airport.code, skyId: null, entityId: null });
        continue;
      }
      const label = place.presentation?.title ?? place.navigation?.localizedName ?? "";
      console.log(
        `  ${airport.code}: skyId=${place.skyId} entityId=${place.entityId}  (${label})`,
      );
      resolved.push({ code: airport.code, skyId: place.skyId, entityId: place.entityId });
    } catch (err) {
      console.error(`  ${airport.code}: ${(err as Error).message}`);
      resolved.push({ code: airport.code, skyId: null, entityId: null });
    }
  }

  console.log("\n--- Paste each skyId/entityId into the matching entry in lib/seedData.ts ---");
  for (const r of resolved) {
    const skyId = r.skyId ? `"${r.skyId}"` : "null";
    const entityId = r.entityId ? `"${r.entityId}"` : "null";
    console.log(`  ${r.code}:  skyId: ${skyId}, entityId: ${entityId},`);
  }
  console.log("\nThen: npm run db:seed  (persists the codes into the airports table).");
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
