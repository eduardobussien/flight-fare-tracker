//
//  MoneyTests.swift
//  FlightFareTrackerTests
//
//  Dollars / euros / both: conversion, formatting, the exchange-rate response,
//  and remembering the last rate for offline use. No network.
//

import Foundation
import Testing
@testable import FlightFareTracker

struct PriceFormatterTests {
    private let rate = 0.89381   // 1 USD in EUR (a real ECB rate)

    @Test func dollarsShowsOnlyDollars() {
        let prices = PriceFormatter(display: .dollars, eurPerUSD: rate)
        #expect(prices.primary(55) == "$55")
        #expect(prices.secondary(55) == nil)
        #expect(prices.note == nil)
    }

    @Test func eurosConvertsFromDollars() {
        let prices = PriceFormatter(display: .euros, eurPerUSD: rate)
        #expect(prices.primary(55) == "€49")        // 55 × 0.894 = 49.2
        #expect(prices.secondary(55) == nil)
        #expect(prices.note?.contains("European Central Bank") == true)
    }

    @Test func bothShowsDollarsWithConvertedEuros() {
        let prices = PriceFormatter(display: .both, eurPerUSD: rate)
        #expect(prices.primary(412) == "$412")
        #expect(prices.secondary(412) == "≈ €368")  // 412 × 0.894 = 368.2
        #expect(prices.spoken(412) == "$412, about €368")
    }

    @Test func withoutARateEurosFallBackToDollarsAndSaySo() {
        let prices = PriceFormatter(display: .euros, eurPerUSD: nil)
        #expect(prices.primary(55) == "$55")
        #expect(PriceFormatter(display: .both, eurPerUSD: nil).secondary(55) == nil)
        #expect(prices.note?.contains("hasn't loaded") == true)
    }

    @Test func eurosAreNeverConvertedTwice() {
        let prices = PriceFormatter(display: .both, eurPerUSD: rate)
        #expect(prices.primary(49, currency: "EUR") == "€49")
        #expect(prices.secondary(49, currency: "EUR") == nil)
    }
}

struct ExchangeRateTests {
    @Test func parsesTheEcbResponse() throws {
        let data = Data(#"{"amount":1.0,"base":"USD","date":"2026-10-26","rates":{"EUR":0.89381}}"#.utf8)
        #expect(try ExchangeRateService.parse(data) == .init(eurPerUSD: 0.89381, date: "2026-10-26"))
    }

    @Test func rejectsWrongBaseMissingEuroOrGarbage() {
        #expect(throws: (any Error).self) {
            _ = try ExchangeRateService.parse(Data(#"{"base":"GBP","date":"2026-10-26","rates":{"EUR":1.1}}"#.utf8))
        }
        #expect(throws: (any Error).self) {
            _ = try ExchangeRateService.parse(Data(#"{"base":"USD","date":"2026-10-26","rates":{}}"#.utf8))
        }
        #expect(throws: (any Error).self) {
            _ = try ExchangeRateService.parse(Data("Not found".utf8))
        }
    }

    @MainActor
    @Test func theLastRateIsRememberedForOfflineUse() throws {
        let defaults = try #require(UserDefaults(suiteName: "MoneyTests-\(UUID().uuidString)"))
        defaults.set(0.9, forKey: "eurPerUSD")
        defaults.set("2026-10-20", forKey: "eurPerUSDDate")

        let store = FaresStore(defaults: defaults)
        #expect(store.eurPerUSD == 0.9)
        #expect(store.rateDate == "2026-10-20")
    }
}
