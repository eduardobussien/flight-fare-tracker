//
//  PriceHistoryTests.swift
//  FlightFareTrackerTests
//
//  Saving snapshots and reading them back as history, against an in-memory
//  SwiftData store (nothing touches the app's real database).
//

import Foundation
import SwiftData
import Testing
@testable import FlightFareTracker

@MainActor
struct PriceHistoryTests {
    let container: ModelContainer
    let store: FaresStore

    init() throws {
        container = try ModelContainer(
            for: FareSnapshot.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        store = FaresStore(modelContext: container.mainContext)
    }

    private let lax = Route(origin: "LAS", destination: "LAX")
    private let sfo = Route(origin: "LAS", destination: "SFO")
    private let stGeorgeToDenver = Route(origin: "SGU", destination: "DEN")

    /// Noon on the day `daysAgo` days before today (local calendar).
    private func day(_ daysAgo: Int, hour: Int = 12) -> Date {
        let today = Calendar.current.startOfDay(for: Date())
        let day = Calendar.current.date(byAdding: .day, value: -daysAgo, to: today)!
        return Calendar.current.date(byAdding: .hour, value: hour, to: day)!
    }

    private func fare(_ route: Route, _ airline: String, _ price: Double, at date: Date) -> Fare {
        Fare(id: 0, routeId: route.id, price: price, currency: "USD",
             marketingCarrier: airline, operatingCarrier: airline,
             isOneworld: Oneworld.isMember(airline), departureDate: "2026-12-01",
             returnDate: nil, fetchedAt: date)
    }

    private func savedRowCount() throws -> Int {
        try container.mainContext.fetchCount(FetchDescriptor<FareSnapshot>())
    }

    @Test func laterRefreshTheSameDayReplacesThatDay() throws {
        store.recordSnapshot([fare(lax, "F9", 20, at: day(0, hour: 9)), fare(lax, "AA", 110, at: day(0, hour: 9))])
        store.recordSnapshot([fare(lax, "F9", 25, at: day(0, hour: 15))])

        #expect(try savedRowCount() == 1)
        #expect(store.priceHistory(for: lax).map(\.price) == [25])
    }

    @Test func historyIsCheapestFarePerDayOldestFirst() throws {
        store.recordSnapshot([fare(lax, "F9", 30, at: day(2)), fare(lax, "AA", 110, at: day(2))])
        store.recordSnapshot([fare(lax, "F9", 22, at: day(1))])
        store.recordSnapshot([fare(lax, "F9", 26, at: day(0)), fare(lax, "WN", 24, at: day(0))])

        let history = store.priceHistory(for: lax)
        #expect(history.map(\.price) == [30, 22, 24])
        #expect(history.map(\.date) == history.map(\.date).sorted())
    }

    @Test func savingAnEarlierDayDoesNotEraseLaterDays() throws {
        // E.g. the clock or time zone moved backwards between fetches.
        store.recordSnapshot([fare(lax, "F9", 22, at: day(0))])
        store.recordSnapshot([fare(lax, "F9", 30, at: day(1))])

        #expect(store.priceHistory(for: lax).map(\.price) == [30, 22])
    }

    @Test func daysOlderThanTheLimitArePruned() throws {
        store.recordSnapshot([fare(lax, "F9", 40, at: day(FaresStore.historyDays + 20))])
        store.recordSnapshot([fare(lax, "F9", 22, at: day(0))])

        #expect(store.priceHistory(for: lax).map(\.price) == [22])
    }

    @Test func refreshingOneAirportKeepsTheOthersSavedToday() throws {
        // Morning: both airports load. Afternoon: only Vegas loads (St. George failed).
        store.recordSnapshot([fare(lax, "F9", 60, at: day(0, hour: 9)), fare(stGeorgeToDenver, "UA", 412, at: day(0, hour: 9))])
        store.recordSnapshot([fare(lax, "F9", 55, at: day(0, hour: 15))], homeAirports: ["LAS"])

        #expect(store.priceHistory(for: lax).map(\.price) == [55])
        #expect(store.priceHistory(for: stGeorgeToDenver).map(\.price) == [412])
    }

    @Test func anAirportThatNowHasNoFaresHasTodayCleared() throws {
        store.recordSnapshot([fare(stGeorgeToDenver, "UA", 412, at: day(0, hour: 9))])
        store.recordSnapshot([], homeAirports: ["SGU"])

        #expect(store.priceHistory(for: stGeorgeToDenver).isEmpty)
    }

    @Test func historyIsPerRoute() throws {
        store.recordSnapshot([fare(lax, "F9", 22, at: day(0)), fare(sfo, "F9", 45, at: day(0))])

        #expect(store.priceHistory(for: lax).map(\.price) == [22])
        #expect(store.priceHistory(for: sfo).map(\.price) == [45])
    }
}
