//
//  NormalizeTests.swift
//  FlightFareTrackerTests
//
//  TravelpayoutsService.normalize: raw API JSON → the app's routes and fares.
//  Uses fixture JSON, so no network or token is involved.
//

import Foundation
import Testing
@testable import FlightFareTracker

struct NormalizeTests {
    /// A trimmed prices_for_dates response in the API's real field names.
    private let sample = Data("""
    {"success": true, "currency": "usd", "data": [
      {"origin":"LAS","destination":"LAX","airline":"F9","price":25,"departure_at":"2026-12-22T19:54:00-08:00"},
      {"origin":"LAS","destination":"LAX","airline":"F9","price":19,"departure_at":"2026-11-11T08:00:00-08:00"},
      {"origin":"LAS","destination":"LAX","airline":"AA","price":110,"departure_at":"2026-10-13T06:00:00-07:00"},
      {"origin":"LAS","destination":"SFO","airline":"F9","price":22,"departure_at":"2026-11-17T10:00:00-08:00"},
      {"origin":"LAS","destination":"PHX","airline":"F9","price":24},
      {"origin":"LAS","destination":"SAN","airline":"F9","price":24},
      {"origin":"LAS","destination":"MOW","airline":"SU","price":5}
    ]}
    """.utf8)

    private func normalize(_ data: Data) throws -> (routes: [Route], fares: [Fare]) {
        try TravelpayoutsService.normalize(data, requestedCurrency: "usd", includeDestination: Airports.isInAmericas)
    }

    @Test func ordersDestinationsByCheapestFareWithStableTies() throws {
        let result = try normalize(sample)
        // PHX and SAN tie at $24: alphabetical, so the order can't flip between refreshes.
        #expect(result.routes.map(\.destination) == ["LAX", "SFO", "PHX", "SAN"])
    }

    @Test func dropsDestinationsOutsideTheAmericas() throws {
        // MOW is the cheapest fare in the sample, but it isn't in the Americas.
        let result = try normalize(sample)
        #expect(!result.routes.contains { $0.destination == "MOW" })
    }

    @Test func keepsCheapestPerAirlineSoOneworldOptionsSurvive() throws {
        let laxFares = try normalize(sample).fares.filter { $0.routeId == "LAS-LAX" }
        #expect(laxFares.map(\.price) == [19, 110])              // F9 $25 dropped, F9 $19 kept
        #expect(laxFares.first { $0.marketingCarrier == "AA" }?.isOneworld == true)
        #expect(laxFares.first { $0.marketingCarrier == "F9" }?.isOneworld == false)
    }

    @Test func normalizesCurrencyAndDates() throws {
        let fare = try #require(try normalize(sample).fares.first)
        #expect(fare.currency == "USD")
        #expect(fare.departureDate == "2026-11-11")              // local calendar date, no time
        #expect(fare.routeId == "LAS-LAX")
    }

    @Test func apiErrorPayloadSurfacesTheApiMessage() {
        let errorPayload = Data(#"{"success": false, "error": "Rate limit exceeded"}"#.utf8)
        #expect {
            _ = try normalize(errorPayload)
        } throws: { error in
            (error as? TravelpayoutsError)?.errorDescription?.contains("Rate limit exceeded") == true
        }
    }

    @Test func successWithoutDataIsEmptyNotAnError() throws {
        let result = try normalize(Data(#"{"success": true, "currency": "usd"}"#.utf8))
        #expect(result.routes.isEmpty && result.fares.isEmpty)
    }

    @Test func garbageIsADecodingError() {
        #expect(throws: TravelpayoutsError.self) {
            _ = try normalize(Data("Unauthorized".utf8))
        }
    }
}
