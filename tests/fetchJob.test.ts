/**
 * Tests for the fetch job (lib/fetchJob.ts) and the live provider's mapping
 * (searchFaresLive in lib/flightProvider.ts). No network: searches are fakes.
 * Run with: npm test
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { runFetchJob } from "../lib/fetchJob";
import { searchFaresLive } from "../lib/flightProvider";
import type { FareInput, Route } from "../lib/types";

const route = (id: number, origin: string, destination: string): Route => ({ id, origin, destination, active: true });
const ROUTES = [route(1, "LAS", "MIA"), route(2, "JFK", "LHR"), route(3, "LAX", "ORD"), route(4, "LAS", "SEA")];

const fare = (routeId: number, price: number): FareInput => ({
  routeId,
  price,
  currency: "USD",
  marketingCarrier: "AA",
  operatingCarrier: "AA",
  isOneworld: true,
  departureDate: "2027-01-10",
  returnDate: "2027-01-15",
  fetchedAt: "2026-12-12T12:00:00.000Z",
});

/** Collects what the job saves. */
function memoryStore() {
  const saved: FareInput[] = [];
  return { saved, save: (fares: FareInput[]) => (saved.push(...fares), fares.length) };
}

test("fetches every route and saves its fares", async () => {
  const store = memoryStore();
  const result = await runFetchJob({ routes: ROUTES, search: async (r) => [fare(r.id, 100), fare(r.id, 200)], save: store.save });
  assert.equal(result.inserted, 8);
  assert.equal(store.saved.length, 8);
  assert.deepEqual(result.failed, []);
  assert.deepEqual(result.skipped, []);
});

test("one route failing doesn't stop the others", async () => {
  const store = memoryStore();
  const lines: string[] = [];
  const result = await runFetchJob({
    routes: ROUTES,
    search: async (r) => {
      if (r.id === 2) throw new Error("Travelpayouts returned HTTP 500.");
      return [fare(r.id, 100)];
    },
    save: store.save,
    log: (l) => lines.push(l),
  });
  assert.deepEqual(result.failed.map((r) => r.id), [2]);
  assert.equal(result.inserted, 3);
  assert.ok(lines.some((l) => l.includes("JFK → LHR: FAILED - Travelpayouts returned HTTP 500.")));
});

test("gives up after 3 failures in a row (e.g. a bad token) instead of trying every route", async () => {
  let calls = 0;
  const result = await runFetchJob({
    routes: ROUTES,
    search: async () => {
      calls++;
      throw new Error("Travelpayouts returned HTTP 401.");
    },
    save: memoryStore().save,
  });
  assert.equal(calls, 3);
  assert.equal(result.failed.length, 3);
  assert.deepEqual(result.skipped.map((r) => r.id), [4]);
});

test("never makes more requests than the per-run limit", async () => {
  let calls = 0;
  const result = await runFetchJob({
    routes: ROUTES,
    search: async (r) => (calls++, [fare(r.id, 100)]),
    save: memoryStore().save,
    maxRoutes: 2,
  });
  assert.equal(calls, 2);
  assert.deepEqual(result.skipped.map((r) => r.id), [3, 4]);
});

test("a route with no prices is fine, not a failure", async () => {
  const lines: string[] = [];
  const result = await runFetchJob({ routes: [ROUTES[0]], search: async () => [], save: memoryStore().save, log: (l) => lines.push(l) });
  assert.deepEqual(result.failed, []);
  assert.equal(result.inserted, 0);
  assert.deepEqual(lines, ["  LAS → MIA: no prices found"]);
});

test("live search asks about the route's airports and files fares under that route", async () => {
  const asked: URL[] = [];
  const fakeFetch = (async (input: string | URL | Request) => {
    asked.push(new URL(String(input)));
    // The real API answers with CITY codes (NYC, LON) even when asked for airports.
    return new Response(
      JSON.stringify({
        success: true,
        currency: "usd",
        data: [
          { origin: "NYC", destination: "LON", origin_airport: "JFK", destination_airport: "LHR", airline: "BA", price: 564, departure_at: "2027-02-01T18:00:00-05:00", return_at: "2027-02-08T10:00:00+00:00" },
          { origin: "NYC", destination: "LON", origin_airport: "JFK", destination_airport: "LHR", airline: "VS", price: 590, departure_at: "2027-02-03T18:00:00-05:00", return_at: "2027-02-09T10:00:00+00:00" },
        ],
      }),
    );
  }) as typeof fetch;

  const fares = await searchFaresLive(route(7, "JFK", "LHR"), { token: "test-token", fetchImpl: fakeFetch });

  assert.equal(asked.length, 1);
  assert.equal(asked[0].searchParams.get("origin"), "JFK");
  assert.equal(asked[0].searchParams.get("destination"), "LHR");
  assert.equal(asked[0].searchParams.get("currency"), "usd"); // default currency
  assert.deepEqual(fares.map((f) => [f.routeId, f.price, f.marketingCarrier, f.isOneworld]), [
    [7, 564, "BA", true],
    [7, 590, "VS", false],
  ]);
  assert.equal(fares[0].departureDate, "2027-02-01");
  assert.equal(fares[0].returnDate, "2027-02-08");
});
