/**
 * Tests for the airport list (lib/seedData.ts): reading FLIGHT_ORIGINS /
 * FLIGHT_DESTINATIONS, the example defaults, and building routes.
 * Run with: npm test
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import {
  AIRPORT_NAMES,
  configuredDestinations,
  configuredOrigins,
  DEFAULT_DESTINATIONS,
  DEFAULT_ORIGINS,
  parseAirportList,
  seedAirports,
  seedRoutePairs,
} from "../lib/seedData";

/** Run `fn` with some env vars set, then put them back exactly as they were. */
function withEnv(vars: Record<string, string | undefined>, fn: () => void) {
  const saved = Object.fromEntries(Object.keys(vars).map((k) => [k, process.env[k]]));
  try {
    for (const [k, v] of Object.entries(vars)) {
      if (v === undefined) delete process.env[k];
      else process.env[k] = v;
    }
    fn();
  } finally {
    for (const [k, v] of Object.entries(saved)) {
      if (v === undefined) delete process.env[k];
      else process.env[k] = v;
    }
  }
}

test("the examples are Las Vegas, New York and Los Angeles", () => {
  assert.deepEqual([...DEFAULT_ORIGINS], ["LAS", "JFK", "LAX"]);
  assert.deepEqual([...DEFAULT_DESTINATIONS], ["MIA", "ORD", "SEA", "CUN", "LHR"]);
});

test("parseAirportList cleans up casing, spaces, commas and duplicates", () => {
  assert.deepEqual(parseAirportList("las, jfk  LAX,,lax", []), ["LAS", "JFK", "LAX"]);
  assert.deepEqual(parseAirportList(" sea ", []), ["SEA"]);
});

test("an empty or missing setting falls back to the examples", () => {
  assert.deepEqual(parseAirportList(undefined, ["AAA"]), ["AAA"]);
  assert.deepEqual(parseAirportList("", ["AAA"]), ["AAA"]);
  assert.deepEqual(parseAirportList("  ,  ", ["AAA"]), ["AAA"]);
});

test("a typo is an error, not silently skipped", () => {
  assert.throws(() => parseAirportList("LAS,JFKK,L4X", []), /JFKK, L4X/);
});

test("the settings are read from the environment, with examples as fallback", () => {
  withEnv({ FLIGHT_ORIGINS: undefined, FLIGHT_DESTINATIONS: undefined }, () => {
    assert.deepEqual(configuredOrigins(), [...DEFAULT_ORIGINS]);
    assert.deepEqual(configuredDestinations(), [...DEFAULT_DESTINATIONS]);
  });
  withEnv({ FLIGHT_ORIGINS: "sfo", FLIGHT_DESTINATIONS: "hnl,mex" }, () => {
    assert.deepEqual(configuredOrigins(), ["SFO"]);
    assert.deepEqual(configuredDestinations(), ["HNL", "MEX"]);
    assert.deepEqual(seedRoutePairs(), [
      { origin: "SFO", destination: "HNL" },
      { origin: "SFO", destination: "MEX" },
    ]);
  });
});

test("the examples make 15 routes (3 origins x 5 destinations)", () => {
  assert.equal(seedRoutePairs(DEFAULT_ORIGINS, DEFAULT_DESTINATIONS).length, 15);
});

test("an airport is never paired with itself", () => {
  const pairs = seedRoutePairs(["LAS", "JFK"], ["JFK", "LAS", "MIA"]);
  assert.deepEqual(pairs, [
    { origin: "LAS", destination: "JFK" },
    { origin: "LAS", destination: "MIA" },
    { origin: "JFK", destination: "LAS" },
    { origin: "JFK", destination: "MIA" },
  ]);
});

test("airports get a friendly name when known, otherwise just the code", () => {
  const airports = seedAirports(["LAS", "XYZ"], ["LAS", "LHR"]);
  assert.deepEqual(airports.map((a) => a.code), ["LAS", "XYZ", "LHR"]); // no duplicates
  assert.equal(airports[0].name, "Las Vegas");
  assert.equal(airports[1].name, null);
  for (const code of [...DEFAULT_ORIGINS, ...DEFAULT_DESTINATIONS]) {
    assert.ok(AIRPORT_NAMES[code], `example airport ${code} should have a name`);
  }
});
