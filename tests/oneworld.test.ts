/**
 * Tests for the oneworld membership logic (lib/oneworld.ts).
 * Run with: npm test
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import {
  ONEWORLD_CARRIERS,
  isOneworldCarrier,
  isOneworldFare,
} from "../lib/oneworld";

test("the maintained list holds all 13 oneworld members", () => {
  assert.equal(Object.keys(ONEWORLD_CARRIERS).length, 13);
  // Spot-check a few the owner cares about.
  assert.ok("IB" in ONEWORLD_CARRIERS); // Iberia
  assert.ok("BA" in ONEWORLD_CARRIERS); // British Airways
  assert.ok("AS" in ONEWORLD_CARRIERS); // Alaska
});

test("isOneworldCarrier matches members and rejects non-members", () => {
  assert.equal(isOneworldCarrier("IB"), true);
  assert.equal(isOneworldCarrier("AA"), true);
  assert.equal(isOneworldCarrier("DL"), false); // Delta
  assert.equal(isOneworldCarrier("UA"), false); // United
});

test("isOneworldCarrier is tolerant of casing, whitespace, and nullish input", () => {
  assert.equal(isOneworldCarrier("ib"), true);
  assert.equal(isOneworldCarrier("  ay  "), true);
  assert.equal(isOneworldCarrier(""), false);
  assert.equal(isOneworldCarrier(null), false);
  assert.equal(isOneworldCarrier(undefined), false);
});

test("isOneworldFare is true when EITHER carrier is a member", () => {
  assert.equal(isOneworldFare("BA", "IB"), true); // both members
  assert.equal(isOneworldFare("DL", "IB"), true); // operated by a member
  assert.equal(isOneworldFare("BA", "DL"), true); // marketed by a member
  assert.equal(isOneworldFare("DL", "UA"), false); // neither
  assert.equal(isOneworldFare(null, "AA"), true); // one side unknown
  assert.equal(isOneworldFare(null, null), false);
});
