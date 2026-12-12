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
    /// A trimmed round-trip prices_for_dates response in the API's real field names.
    private let sample = Data("""
    {"success": true, "currency": "usd", "data": [
      {"origin":"LAS","destination":"LAX","airline":"F9","price":75,"departure_at":"2026-12-18T19:54:00-08:00","return_at":"2026-12-21T10:00:00-08:00"},
      {"origin":"LAS","destination":"LAX","airline":"F9","price":55,"departure_at":"2026-11-13T08:00:00-08:00","return_at":"2026-11-16T18:30:00-08:00","link":"/search/LAS1311LAX16111?t=F9&search_date=15102026&expected_price=55"},
      {"origin":"LAS","destination":"LAX","airline":"AA","price":160,"departure_at":"2026-10-13T06:00:00-07:00","return_at":"2026-10-15T06:00:00-07:00"},
      {"origin":"LAS","destination":"SFO","airline":"F9","price":93,"departure_at":"2026-11-12T10:00:00-08:00","return_at":"2026-11-15T10:00:00-08:00"},
      {"origin":"LAS","destination":"PHX","airline":"F9","price":99,"departure_at":"2026-11-01T10:00:00-07:00","return_at":"2026-11-03T10:00:00-07:00"},
      {"origin":"LAS","destination":"SAN","airline":"F9","price":99,"departure_at":"2026-11-01T10:00:00-07:00","return_at":"2026-11-03T10:00:00-07:00"},
      {"origin":"LAS","destination":"SEA","airline":"AS","price":20,"departure_at":"2026-11-01T10:00:00-07:00"},
      {"origin":"LAS","destination":"MOW","airline":"SU","price":5,"departure_at":"2026-11-01T10:00:00-07:00","return_at":"2026-11-09T10:00:00-07:00"}
    ]}
    """.utf8)

    private func normalize(_ data: Data) throws -> (routes: [Route], fares: [Fare]) {
        try TravelpayoutsService.normalize(data, requestedCurrency: "usd", includeDestination: Airports.isInAmericas)
    }

    @Test func ordersDestinationsByCheapestFareWithStableTies() throws {
        let result = try normalize(sample)
        // PHX and SAN tie at $99: alphabetical, so the order can't flip between refreshes.
        #expect(result.routes.map(\.destination) == ["LAX", "SFO", "PHX", "SAN"])
    }

    @Test func dropsDestinationsOutsideTheAmericas() throws {
        // MOW is the cheapest round trip in the sample, but it isn't in the Americas.
        let result = try normalize(sample)
        #expect(!result.routes.contains { $0.destination == "MOW" })
    }

    @Test func keepsCheapestPerAirlineSoOneworldOptionsSurvive() throws {
        let laxFares = try normalize(sample).fares.filter { $0.routeId == "LAS-LAX" }
        #expect(laxFares.map(\.price) == [55, 160])              // F9 $75 dropped, F9 $55 kept
        #expect(laxFares.first { $0.marketingCarrier == "AA" }?.isOneworld == true)
        #expect(laxFares.first { $0.marketingCarrier == "F9" }?.isOneworld == false)
    }

    @Test func roundTripsOnly() throws {
        // SEA has only a one-way fare ($20, the cheapest in the sample): dropped.
        let result = try normalize(sample)
        #expect(!result.routes.contains { $0.destination == "SEA" })
        #expect(result.fares.allSatisfy { $0.returnDate != nil })
    }

    @Test func normalizesCurrencyDatesAndTripLength() throws {
        let fare = try #require(try normalize(sample).fares.first)
        #expect(fare.currency == "USD")
        #expect(fare.routeId == "LAS-LAX")
        #expect(fare.departureDate == "2026-11-13")              // local calendar date, no time
        #expect(fare.returnDate == "2026-11-16")
        #expect(fare.nights == 3)
        #expect(fare.homeAirport?.code == "LAS")
    }

    @Test func readsSeenDateAndCheckPriceLinkFromTheSearchLink() throws {
        let fare = try #require(try normalize(sample).fares.first)
        let seen = try #require(fare.seenOn)
        #expect(DateDisplay.monthDay(seen) == "Oct 15")
        #expect(fare.checkURL?.host() == "www.aviasales.com")
        #expect(fare.checkURL?.path().hasPrefix("/search/LAS1311LAX16111") == true)
    }

    @Test func routesAreFiledUnderTheAirportAskedFor() throws {
        // Asked for JFK, the API answers with the city code NYC.
        let payload = Data(#"""
        {"success": true, "currency": "usd", "data": [
          {"origin":"NYC","destination":"MIA","airline":"AA","price":155,"departure_at":"2027-01-20T10:00:00-05:00","return_at":"2027-01-26T10:00:00-05:00"}
        ]}
        """#.utf8)
        let result = try TravelpayoutsService.normalize(
            payload, requestedOrigin: "JFK", requestedCurrency: "usd", includeDestination: Airports.isInAmericas)
        #expect(result.routes.map(\.id) == ["JFK-MIA"])
        #expect(result.fares.first?.homeAirport?.code == "JFK")
    }

    @Test func missingOrOddLinksGiveNoSeenDate() {
        #expect(TravelpayoutsService.searchDate(fromLink: "/search/LAS?t=x") == nil)
        #expect(TravelpayoutsService.searchDate(fromLink: "/search/LAS?search_date=2026") == nil)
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
