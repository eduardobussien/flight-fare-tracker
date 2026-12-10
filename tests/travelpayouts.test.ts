/**
 * Tests for the Travelpayouts client (lib/travelpayouts.ts).
 * No network and no real token: the API is replaced by saved sample JSON and a
 * fake `fetch`. Mirrors the iOS NormalizeTests. Run with: npm test
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import {
  fetchCheapestRoundTrips,
  hasTravelpayoutsToken,
  normalizeDeals,
  searchDateFromLink,
  TravelpayoutsError,
} from "../lib/travelpayouts";

/** A trimmed round-trip prices_for_dates response, in the API's real field names. */
const SAMPLE = {
  success: true,
  currency: "usd",
  data: [
    { origin: "LAS", destination: "LAX", airline: "F9", price: 75, departure_at: "2026-12-18T19:54:00-08:00", return_at: "2026-12-21T10:00:00-08:00" },
    { origin: "LAS", destination: "LAX", airline: "F9", price: 55, departure_at: "2026-11-13T08:00:00-08:00", return_at: "2026-11-16T18:30:00-08:00", link: "/search/LAS1311LAX16111?t=F9&search_date=15102026&expected_price=55" },
    { origin: "LAS", destination: "LAX", airline: "AA", price: 160, departure_at: "2026-10-13T06:00:00-07:00", return_at: "2026-10-15T06:00:00-07:00" },
    { origin: "LAS", destination: "SFO", airline: "F9", price: 93, departure_at: "2026-11-12T10:00:00-08:00", return_at: "2026-11-15T10:00:00-08:00" },
    { origin: "LAS", destination: "PHX", airline: "F9", price: 99, departure_at: "2026-11-01T10:00:00-07:00", return_at: "2026-11-03T10:00:00-07:00" },
    { origin: "LAS", destination: "SAN", airline: "F9", price: 99, departure_at: "2026-11-01T10:00:00-07:00", return_at: "2026-11-03T10:00:00-07:00" },
    { origin: "LAS", destination: "SEA", airline: "AS", price: 20, departure_at: "2026-11-01T10:00:00-07:00" },
    { origin: "LAS", destination: "MOW", airline: "SU", price: 5, departure_at: "2026-11-01T10:00:00-07:00", return_at: "2026-11-09T10:00:00-07:00" },
  ],
};

const FETCHED_AT = "2026-12-09T12:00:00.000Z";
const notMoscow = (iata: string) => iata !== "MOW";
const normalize = (raw: unknown = SAMPLE) =>
  normalizeDeals(raw, { requestedCurrency: "usd", includeDestination: notMoscow, fetchedAt: FETCHED_AT });

// --- normalizeDeals ------------------------------------------------------------

test("orders destinations by cheapest fare, ties alphabetical (stable between refreshes)", () => {
  const destinations = [...new Set(normalize().map((d) => d.destination))];
  // PHX and SAN tie at $99.
  assert.deepEqual(destinations, ["LAX", "SFO", "PHX", "SAN"]);
});

test("drops destinations the filter rejects", () => {
  // MOW is the cheapest round trip in the sample, but the filter rejects it.
  assert.ok(!normalize().some((d) => d.destination === "MOW"));
  // Without a filter, everything is kept.
  const all = normalizeDeals(SAMPLE, { requestedCurrency: "usd" });
  assert.ok(all.some((d) => d.destination === "MOW"));
});

test("keeps the cheapest fare per airline, so oneworld options survive", () => {
  const lax = normalize().filter((d) => d.destination === "LAX");
  assert.deepEqual(lax.map((d) => d.price), [55, 160]); // F9 $75 dropped, F9 $55 kept
  assert.equal(lax.find((d) => d.marketingCarrier === "AA")?.isOneworld, true);
  assert.equal(lax.find((d) => d.marketingCarrier === "F9")?.isOneworld, false);
});

test("round trips only", () => {
  const deals = normalize();
  // SEA only has a one-way fare ($20, the cheapest in the sample): dropped.
  assert.ok(!deals.some((d) => d.destination === "SEA"));
  assert.ok(deals.every((d) => d.returnDate !== null));
});

test("normalizes currency, dates, carriers and the fetch timestamp", () => {
  const first = normalize()[0];
  assert.equal(first.origin, "LAS");
  assert.equal(first.destination, "LAX");
  assert.equal(first.currency, "USD");
  assert.equal(first.departureDate, "2026-11-13"); // local calendar date, no time
  assert.equal(first.returnDate, "2026-11-16");
  assert.equal(first.marketingCarrier, "F9");
  assert.equal(first.operatingCarrier, "F9");
  assert.equal(first.fetchedAt, FETCHED_AT);
});

test("reads the seen-on date and the check-price link from the search link", () => {
  const first = normalize()[0];
  assert.equal(first.seenOn, "2026-10-15");
  assert.equal(first.checkUrl, "https://www.aviasales.com/search/LAS1311LAX16111?t=F9&search_date=15102026&expected_price=55");
  const noLink = normalize().find((d) => d.marketingCarrier === "AA");
  assert.equal(noLink?.seenOn, null);
  assert.equal(noLink?.checkUrl, null);
});

test("missing or odd search dates give no seen-on date", () => {
  assert.equal(searchDateFromLink("/search/LAS?t=x"), null);
  assert.equal(searchDateFromLink("/search/LAS?search_date=2026"), null);
  assert.equal(searchDateFromLink("/search/LAS?search_date=31022026"), null); // Feb 31
});

test("uses the requested currency when the response doesn't say", () => {
  const { currency: _omit, ...noCurrency } = SAMPLE;
  void _omit;
  const deals = normalizeDeals(noCurrency, { requestedCurrency: "eur" });
  assert.ok(deals.every((d) => d.currency === "EUR"));
});

test("accepts the response as raw text too", () => {
  assert.deepEqual(normalize(JSON.stringify(SAMPLE)), normalize());
});

test("an API error payload surfaces the API's message", () => {
  assert.throws(
    () => normalize({ success: false, error: "Rate limit exceeded" }),
    (e: unknown) =>
      e instanceof TravelpayoutsError && e.kind === "apiUnsuccessful" && e.message.includes("Rate limit exceeded"),
  );
});

test("success without data is empty, not an error", () => {
  assert.deepEqual(normalize({ success: true, currency: "usd" }), []);
});

test("garbage is a decoding error", () => {
  for (const bad of ["Unauthorized", { hello: "world" }, null]) {
    assert.throws(
      () => normalize(bad),
      (e: unknown) => e instanceof TravelpayoutsError && e.kind === "decoding",
    );
  }
});

// --- fetchCheapestRoundTrips (fake network) -------------------------------------

/** A fake fetch that records what it was asked and returns a canned response. */
function fakeFetch(body: unknown, status = 200) {
  const calls: Array<{ url: URL; headers: Record<string, string> }> = [];
  const impl = (async (input: string | URL | Request, init?: RequestInit) => {
    calls.push({ url: new URL(String(input)), headers: (init?.headers ?? {}) as Record<string, string> });
    return new Response(typeof body === "string" ? body : JSON.stringify(body), { status });
  }) as typeof fetch;
  return { impl, calls };
}

test("sends a round-trip request with the token in a header, never the URL", async () => {
  const { impl, calls } = fakeFetch(SAMPLE);
  const deals = await fetchCheapestRoundTrips(
    { origin: "LAS", currency: "USD", departureAt: "2027-01", includeDestination: notMoscow },
    { token: "test-token-123", fetchImpl: impl },
  );

  assert.equal(calls.length, 1);
  const { url, headers } = calls[0];
  assert.equal(url.origin + url.pathname, "https://api.travelpayouts.com/aviasales/v3/prices_for_dates");
  assert.equal(url.searchParams.get("origin"), "LAS");
  assert.equal(url.searchParams.get("currency"), "usd");
  assert.equal(url.searchParams.get("one_way"), "false");
  assert.equal(url.searchParams.get("departure_at"), "2027-01");
  assert.equal(url.searchParams.has("destination"), false);
  assert.equal(headers["X-Access-Token"], "test-token-123");
  assert.ok(!url.href.includes("test-token-123"), "token must not appear in the URL");

  assert.deepEqual([...new Set(deals.map((d) => d.destination))], ["LAX", "SFO", "PHX", "SAN"]);
});

test("passes a destination when one is given", async () => {
  const { impl, calls } = fakeFetch(SAMPLE);
  await fetchCheapestRoundTrips({ origin: "LAS", destination: "LAX", currency: "usd" }, { token: "t", fetchImpl: impl });
  assert.equal(calls[0].url.searchParams.get("destination"), "LAX");
});

test("a missing or placeholder token fails before any request is made", async () => {
  for (const token of ["", "   ", "your-travelpayouts-token-here"]) {
    const { impl, calls } = fakeFetch(SAMPLE);
    await assert.rejects(
      fetchCheapestRoundTrips({ origin: "LAS", currency: "usd" }, { token, fetchImpl: impl }),
      (e: unknown) => e instanceof TravelpayoutsError && e.kind === "missingToken",
    );
    assert.equal(calls.length, 0);
  }
  assert.equal(hasTravelpayoutsToken("your-travelpayouts-token-here"), false);
  assert.equal(hasTravelpayoutsToken("abc123"), true);
});

test("an HTTP error status becomes a clear error", async () => {
  const { impl } = fakeFetch("Unauthorized", 401);
  await assert.rejects(
    fetchCheapestRoundTrips({ origin: "LAS", currency: "usd" }, { token: "t", fetchImpl: impl }),
    (e: unknown) => e instanceof TravelpayoutsError && e.kind === "badStatus" && e.message.includes("401"),
  );
});
