/**
 * oneworld alliance membership.
 *
 * The owner earns oneworld points (Iberia frequent flyer), so every fare is
 * flagged `is_oneworld` at ingest time by matching its carrier against this
 * list. Keeping the list here - one maintained place - means adding/removing a
 * carrier never touches ingest or dashboard code.
 *
 * Note (from the bible): the API tells us *which* airline flies a segment, not
 * how many points it earns - earning depends on fare/booking class, which lives
 * in Iberia's award charts, not the fare response. So this reliably answers
 * "is it oneworld?" only; any Avios figure is a separate, rough estimate.
 */

/** oneworld member carriers by IATA airline code. */
export const ONEWORLD_CARRIERS: Record<string, string> = {
  AA: "American Airlines",
  BA: "British Airways",
  IB: "Iberia",
  AY: "Finnair",
  QR: "Qatar Airways",
  CX: "Cathay Pacific",
  JL: "Japan Airlines",
  QF: "Qantas",
  MH: "Malaysia Airlines",
  RJ: "Royal Jordanian",
  AS: "Alaska Airlines",
  UL: "SriLankan Airlines",
  FJ: "Fiji Airways",
  AT: "Royal Air Maroc",
  WY: "Oman Air", // joined 2025
  HA: "Hawaiian Airlines", // joined April 2026
};

/** The set of oneworld IATA codes, uppercased, for quick lookup. */
const ONEWORLD_CODES = new Set(Object.keys(ONEWORLD_CARRIERS));

/**
 * Is this carrier code a oneworld member?
 * Accepts any casing / surrounding whitespace; empty/nullish → false.
 */
export function isOneworldCarrier(code: string | null | undefined): boolean {
  if (!code) return false;
  return ONEWORLD_CODES.has(code.trim().toUpperCase());
}

/**
 * Is a fare "oneworld" given its marketing and/or operating carrier?
 * A fare counts as oneworld if *either* carrier is a member - the owner can
 * credit the flight to Iberia whichever way it's ticketed. Callers decide
 * which fields to pass; either may be null.
 */
export function isOneworldFare(
  marketingCarrier: string | null | undefined,
  operatingCarrier: string | null | undefined,
): boolean {
  return isOneworldCarrier(marketingCarrier) || isOneworldCarrier(operatingCarrier);
}
