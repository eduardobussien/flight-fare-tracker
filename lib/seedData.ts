/**
 * Seed data - origins, destinations, and airport metadata.
 *
 * Destinations and routes are stored as *data*, not hardcoded logic (bible §5),
 * so this file is the one place to edit what gets tracked. Drive times/coords
 * are approximate seed values - verify before relying on them for the
 * "true cost" stretch feature.
 */
import type { Airport } from "./types";

/** Origin airports near Cedar City, UT to compare (bible §5). */
export const ORIGIN_CODES = ["CDC", "SGU", "SLC", "LAS"] as const;

/**
 * Destination airports to track. Start with the Canary Islands (bible §5);
 * add more here as data - no code changes needed elsewhere.
 */
export const DESTINATION_CODES = ["LPA", "TFN"] as const;

/**
 * Airport metadata for the drive-time stretch feature. Coordinates and drive
 * minutes from Cedar City are approximate seed values.
 *
 * `skyId` / `entityId` are Sky Scrapper's own place codes, needed by the live
 * flight search (Phase 1). They start null and are filled in once by
 * `npm run resolve:airports` (which prints paste-ready values). Baking them in
 * here means the live fetch never spends quota resolving codes on every run.
 */
export const AIRPORTS: Airport[] = [
  // Origins
  {
    code: "CDC",
    name: "Cedar City Regional",
    lat: 37.701,
    lng: -113.099,
    driveMinutesFromCdc: 10,
    skyId: null,
    entityId: null,
  },
  {
    code: "SGU",
    name: "St George Regional",
    lat: 37.036,
    lng: -113.51,
    driveMinutesFromCdc: 45,
    skyId: null,
    entityId: null,
  },
  {
    code: "SLC",
    name: "Salt Lake City Intl",
    lat: 40.788,
    lng: -111.978,
    driveMinutesFromCdc: 225, // ~3.5 to 4 hr
    skyId: null,
    entityId: null,
  },
  {
    code: "LAS",
    name: "Harry Reid Intl (Las Vegas)",
    lat: 36.08,
    lng: -115.152,
    driveMinutesFromCdc: 165, // ~2.5 to 3 hr
    skyId: null,
    entityId: null,
  },
  // Destinations (no drive-from-CDC relevance)
  {
    code: "LPA",
    name: "Gran Canaria (Las Palmas)",
    lat: 27.931,
    lng: -15.386,
    driveMinutesFromCdc: null,
    skyId: null,
    entityId: null,
  },
  {
    code: "TFN",
    name: "Tenerife North",
    lat: 28.482,
    lng: -16.341,
    driveMinutesFromCdc: null,
    skyId: null,
    entityId: null,
  },
];

/**
 * The routes to track: every origin × every destination, all active.
 * Returned as plain pairs so the seeder can upsert them.
 */
export function seedRoutePairs(): Array<{ origin: string; destination: string }> {
  const pairs: Array<{ origin: string; destination: string }> = [];
  for (const origin of ORIGIN_CODES) {
    for (const destination of DESTINATION_CODES) {
      pairs.push({ origin, destination });
    }
  }
  return pairs;
}
