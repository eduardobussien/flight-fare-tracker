/**
 * Tests for the dashboard's "cheapest" query (lib/repository.ts) against a
 * throwaway SQLite database in the system temp folder. Run with: npm test
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import type { FareInput } from "../lib/types";

// Point the database at a fresh temp file BEFORE the db module loads.
process.env.FLIGHT_FARE_DB_PATH = join(mkdtempSync(join(tmpdir(), "fft-test-")), "test.db");

const fare = (routeId: number, price: number, fetchedAt: string, isOneworld = false): FareInput => ({
  routeId,
  price,
  currency: "USD",
  marketingCarrier: isOneworld ? "AA" : "F9",
  operatingCarrier: isOneworld ? "AA" : "F9",
  isOneworld,
  departureDate: "2027-01-10",
  returnDate: "2027-01-15",
  fetchedAt,
});

test("'cheapest now' comes from the latest fetch, not an old lower price", async () => {
  const repo = await import("../lib/repository");
  const routeId = repo.upsertRoute("LAS", "MIA");

  // Last week a $99 fare was seen; today's fetch only has $180 and $250.
  repo.insertFares([fare(routeId, 99, "2026-12-05T12:00:00.000Z")]);
  repo.insertFares([
    fare(routeId, 250, "2026-12-12T12:00:00.000Z", true),
    fare(routeId, 180, "2026-12-12T12:00:00.000Z"),
  ]);

  assert.equal(repo.getCheapestFareForRoute(routeId)?.price, 180);
  assert.equal(repo.getCheapestFareForRoute(routeId, { oneworldOnly: true })?.price, 250);

  // The old price still counts in the history chart.
  assert.deepEqual(repo.getPriceHistoryForRoute(routeId).map((p) => p.price), [99, 180]);
});

test("a route with no fares has no cheapest fare", async () => {
  const repo = await import("../lib/repository");
  const routeId = repo.upsertRoute("JFK", "SEA");
  assert.equal(repo.getCheapestFareForRoute(routeId), null);
});
