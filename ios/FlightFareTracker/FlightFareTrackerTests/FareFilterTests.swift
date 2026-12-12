//
//  FareFilterTests.swift
//  FlightFareTrackerTests
//
//  FareFilter: the single filter (airport, oneworld, trip length, days) that the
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
        let newYorkOneworld = trip("JFK-HOU", "AA", 392)
        #expect(FareFilter(airport: HomeAirport(code: "JFK")).matches(newYorkOneworld))
        #expect(!FareFilter(airport: HomeAirport(code: "JFK")).matches(vegasBudget))
        #expect(FareFilter(oneworldOnly: true).matches(newYorkOneworld))
        #expect(!FareFilter(oneworldOnly: true).matches(vegasBudget))
    }
}

struct WeekdayTests {
    @Test func weekdayComesFromTheCalendarDate() {
        #expect(Weekday(isoDate: "2026-11-12") == .thursday)
        #expect(Weekday(isoDate: "2026-11-13") == .friday)
        #expect(Weekday(isoDate: "2026-11-16") == .monday)
        #expect(Weekday(isoDate: nil) == nil)
        #expect(Weekday(isoDate: "nope") == nil)
    }

    @Test func savedDaysRoundTrip() {
        let days: Set<Weekday> = [.friday, .saturday]
        #expect(Weekday.days(fromStorage: Weekday.storageString(days)) == days)
        #expect(Weekday.storageString(Set(Weekday.allCases)) == "")             // every day = ""
        #expect(Weekday.days(fromStorage: "") == Set(Weekday.allCases))
        #expect(Weekday.days(fromStorage: "garbage") == Set(Weekday.allCases))  // never "no days"
    }

    @Test func summaryReadsSundayFirst() {
        #expect(Weekday.summary([.monday, .sunday]) == "Sun/Mon")
        #expect(Weekday.summary(nil) == "any day")
        #expect(FareFilter(nights: 2...3, leaveDays: [.friday, .saturday], returnDays: [.sunday, .monday]).tripSummary
                == "2–3 nights · Fri/Sat → Sun/Mon")
    }
}

struct TripPresetTests {
    private func preset(_ name: String) throws -> TripPreset {
        try #require(TripPreset.all.first { $0.name == name })
    }

    @Test func longWeekendIsThursdayOrFridayToSundayOrMonday() throws {
        let filter = try preset("Long weekend").applied(to: FareFilter())
        #expect(filter.matches(trip("LAS-LAX", "F9", 55, leave: "2026-11-12", back: "2026-11-16")))   // Thu → Mon, 4 nights
        #expect(filter.matches(trip("LAS-LAX", "F9", 55, leave: "2026-11-13", back: "2026-11-16")))   // Fri → Mon, 3 nights
        #expect(!filter.matches(trip("LAS-LAX", "F9", 55, leave: "2026-11-10", back: "2026-11-13")))  // leaves Tuesday
        #expect(!filter.matches(trip("LAS-LAX", "F9", 55, leave: "2026-11-13", back: "2026-11-17")))  // back Tuesday
    }

    @Test func weekendIsFridayOrSaturdayForTwoOrThreeNights() throws {
        let filter = try preset("Weekend").applied(to: FareFilter())
        #expect(filter.matches(trip("LAS-LAX", "F9", 55, leave: "2026-11-13", back: "2026-11-15")))   // Fri → Sun
        #expect(!filter.matches(trip("LAS-LAX", "F9", 55, leave: "2026-11-12", back: "2026-11-15")))  // leaves Thursday
    }

    @Test func lengthOnlyPresetsAllowAnyDay() throws {
        let filter = try preset("About a week").applied(to: FareFilter())
        #expect(filter.matches(trip("LAS-LAX", "F9", 55, leave: "2026-11-11", back: "2026-11-18")))   // Wed → Wed, 7 nights
    }

    @Test func presetsKeepTheAirportAndOneworldChoice() throws {
        let filter = try preset("Weekend").applied(to: FareFilter(airport: HomeAirport(code: "JFK"), oneworldOnly: true))
        #expect(filter.airport?.code == "JFK" && filter.oneworldOnly)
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
