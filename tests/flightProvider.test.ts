/**
 * Tests for the mock flight provider (lib/flightProvider.ts).
 * These assert the Phase 0 contract: no network, normalized output, and a
 * correctly computed oneworld flag. Run with: npm test
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { searchFares, isMockMode } from "../lib/flightProvider";
import { isOneworldFare } from "../lib/oneworld";
import type { Route, DateRange } from "../lib/types";

const route: Route = { id: 1, origin: "LAS", destination: "LPA", active: true };
const range: DateRange = { departureDate: "2026-11-01", returnDate: "2026-11-11" };

test("the provider is in mock mode by default (no API key needed)", () => {
  assert.equal(isMockMode(), true);
});

test("searchFares returns normalized, well-formed fares", async () => {
  const fares = await searchFares(route, range);
  assert.ok(fares.length > 0, "expected at least one fare");

  for (const f of fares) {
    assert.equal(f.routeId, route.id);
    assert.equal(f.currency, "USD");
    assert.ok(Number.isInteger(f.price), "price is a whole dollar amount");
    assert.ok(f.price >= 220 && f.price <= 780, `price ${f.price} in expected band`);
    assert.match(f.departureDate ?? "", /^\d{4}-\d{2}-\d{2}$/);
    assert.match(f.returnDate ?? "", /^\d{4}-\d{2}-\d{2}$/);
    assert.ok(!Number.isNaN(Date.parse(f.fetchedAt)), "fetchedAt is a valid timestamp");
  }
});

test("the oneworld flag is computed from the carrier codes", async () => {
  const fares = await searchFares(route, range);
  for (const f of fares) {
    assert.equal(
      f.isOneworld,
      isOneworldFare(f.marketingCarrier, f.operatingCarrier),
      "stored flag must match a fresh computation from the carriers",
    );
  }
});

test("prices are deterministic across calls on the same inputs", async () => {
  const a = await searchFares(route, range);
  const b = await searchFares(route, range);
  assert.equal(a.length, b.length);
  // Same route + dates + carriers seed the same prices, so history is stable
  // within a day while fetchedAt still advances.
  const pricesA = a.map((f) => f.price);
  const pricesB = b.map((f) => f.price);
  assert.deepEqual(pricesA, pricesB);
});
