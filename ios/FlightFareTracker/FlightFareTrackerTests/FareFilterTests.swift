//
//  FareFilterTests.swift
//  FlightFareTrackerTests
//
//  FareFilter: the single filter (airport, oneworld, trip length) that the
//  list, the cheapest-trip card, the detail screen and history all apply.
//

import Foundation
import SwiftData
import Testing
@testable import FlightFareTracker

private func trip(_ route: String, _ airline: String, _ price: Double,
                  leave: String = "2026-11-13", back: String? = "2026-11-16",
                  at fetchedAt: Date = Date()) -> Fare {
    Fare(id: 0, routeId: route, price: price, currency: "USD",
         marketingCarrier: airline, operatingCarrier: airline,
         isOneworld: Oneworld.isMember(airline),
         departureDate: leave, returnDate: back, fetchedAt: fetchedAt)
}

struct FareFilterTests {
    @Test func tripLengthBoundsAreInclusive() {
        let filter = FareFilter(nights: 2...14)
        #expect(filter.matches(trip("LAS-LAX", "F9", 55, leave: "2026-11-13", back: "2026-11-15")))   // 2 nights
        #expect(filter.matches(trip("LAS-LAX", "F9", 55, leave: "2026-11-01", back: "2026-11-15")))   // 14 nights
        #expect(!filter.matches(trip("LAS-LAX", "F9", 55, leave: "2026-11-01", back: "2026-11-30")))  // 29 nights
        #expect(!filter.matches(trip("LAS-LAX", "F9", 55, leave: "2026-11-13", back: "2026-11-14")))  // 1 night
    }

    @Test func unknownTripLengthOnlyPassesWithoutALengthFilter() {
        let oneWay = trip("LAS-LAX", "F9", 55, back: nil)
        #expect(FareFilter().matches(oneWay))
        #expect(!FareFilter(nights: 2...14).matches(oneWay))
    }

    @Test func airportAndOneworld() {
        let vegasBudget = trip("LAS-LAX", "F9", 55)
        let stGeorgeOneworld = trip("SGU-HOU", "AA", 392)
        #expect(FareFilter(airport: .stGeorge).matches(stGeorgeOneworld))
        #expect(!FareFilter(airport: .stGeorge).matches(vegasBudget))
        #expect(FareFilter(oneworldOnly: true).matches(stGeorgeOneworld))
        #expect(!FareFilter(oneworldOnly: true).matches(vegasBudget))
    }
}

@MainActor
struct FilteredHistoryTests {
    @Test func historyIgnoresTripsOutsideTheLength() throws {
        let container = try ModelContainer(for: FareSnapshot.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let store = FaresStore(modelContext: container.mainContext)
        let lax = Route(origin: "LAS", destination: "LAX")
        // Today the cheapest saved trip is a 29-night one; the 3-night one costs more.
        store.recordSnapshot([
            trip("LAS-LAX", "F9", 40, leave: "2026-11-01", back: "2026-11-30"),
            trip("LAS-LAX", "F9", 55, leave: "2026-11-13", back: "2026-11-16"),
        ])

        #expect(store.priceHistory(for: lax).map(\.price) == [40])
        #expect(store.priceHistory(for: lax, matching: FareFilter(nights: 2...14)).map(\.price) == [55])
    }
}
