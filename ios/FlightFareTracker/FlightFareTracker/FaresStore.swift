//
//  FaresStore.swift
//  FlightFareTracker
//
//  Observable source of truth for the UI. Loads the cheapest deals out of
//  Las Vegas from Travelpayouts, holds the routes/fares plus loading/error
//  state, saves each fetch on the device (SwiftData) and reads it back as
//  price history. Previews use sample data and no database.
//

import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class FaresStore {
    private(set) var routes: [Route] = []
    private(set) var fares: [Fare] = []
    private(set) var isLoading = false
    /// False until the first fetch finishes (success or failure), so the UI
    /// shows a spinner — not the "no deals" empty state — before data arrives.
    private(set) var hasLoaded = false
    private(set) var errorMessage: String?
    /// When the currently shown prices were fetched (nil until the first success).
    private(set) var lastUpdated: Date?

    private let service: TravelpayoutsService
    /// Where fetched fares are saved to build real price history. Nil in
    /// previews, which then simply skip saving.
    private let modelContext: ModelContext?

    /// How many days of saved history to keep on the device.
    static let historyDays = 180

    init(service: TravelpayoutsService = TravelpayoutsService(), modelContext: ModelContext? = nil) {
        self.service = service
        self.modelContext = modelContext
    }

    /// Fetch the cheapest real deals out of LAS.
    func load() async {
        // One fetch at a time: .task, pull-to-refresh, and Retry can all fire,
        // and overlapping requests would race to overwrite each other.
        guard !isLoading else { return }
        isLoading = true
        defer {
            isLoading = false
            hasLoaded = true
        }
        do {
            let result = try await service.cheapestDeals()
            routes = result.routes
            fares = result.fares
            errorMessage = nil
            lastUpdated = result.fares.first?.fetchedAt ?? Date()
            recordSnapshot(result.fares)
        } catch {
            // Keep any previously loaded fares; the UI shows the error alongside.
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    // MARK: History (SwiftData)

    /// Save this fetch as today's snapshot. Keeps one set per day (a later
    /// refresh the same day replaces it) and drops days past `historyDays`,
    /// so storage stays bounded no matter how often you refresh.
    /// (Internal rather than private so the unit tests can exercise it.)
    func recordSnapshot(_ fares: [Fare]) {
        guard let modelContext, let fetchedAt = fares.first?.fetchedAt else { return }
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: fetchedAt)
        let startOfNextDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? startOfDay
        let cutoff = calendar.date(byAdding: .day, value: -Self.historyDays, to: startOfDay) ?? startOfDay
        do {
            // Replace only this fetch's own day (not later days, in case the
            // clock or time zone moved backwards), and prune expired days.
            try modelContext.delete(
                model: FareSnapshot.self,
                where: #Predicate {
                    ($0.fetchedAt >= startOfDay && $0.fetchedAt < startOfNextDay) || $0.fetchedAt < cutoff
                }
            )
            for fare in fares {
                modelContext.insert(FareSnapshot(fare: fare))
            }
            try modelContext.save()
        } catch {
            // History is best-effort: never let a save problem hide live prices.
            print("FareSnapshot save failed: \(error)")
        }
    }

    // MARK: Queries (operate on the currently loaded fares/routes)

    func cheapestFare(for route: Route, oneworldOnly: Bool = false) -> Fare? {
        fares
            .filter { $0.routeId == route.id && (!oneworldOnly || $0.isOneworld) }
            .min { $0.price < $1.price }
    }

    func sortedFares(for route: Route) -> [Fare] {
        fares.filter { $0.routeId == route.id }.sorted { $0.price < $1.price }
    }

    func overallCheapest(oneworldOnly: Bool = false) -> (route: Route, fare: Fare)? {
        routes
            .compactMap { route in cheapestFare(for: route, oneworldOnly: oneworldOnly).map { (route, $0) } }
            .min { $0.1.price < $1.1.price }
    }

    func routesByCheapestPrice(oneworldOnly: Bool = false) -> [Route] {
        routes.sorted { lhs, rhs in
            let lhsPrice = cheapestFare(for: lhs, oneworldOnly: oneworldOnly)?.price ?? .greatestFiniteMagnitude
            let rhsPrice = cheapestFare(for: rhs, oneworldOnly: oneworldOnly)?.price ?? .greatestFiniteMagnitude
            return lhsPrice < rhsPrice
        }
    }

    /// Real price history for a route from the saved snapshots: the cheapest
    /// fare saved on each day, oldest first. Empty without a database (previews)
    /// or before anything has been saved.
    func priceHistory(for route: Route) -> [PricePoint] {
        guard let modelContext else { return [] }
        let routeId = route.id
        let descriptor = FetchDescriptor<FareSnapshot>(
            predicate: #Predicate { $0.routeId == routeId },
            sortBy: [SortDescriptor(\.fetchedAt)]
        )
        let snapshots: [FareSnapshot]
        do {
            snapshots = try modelContext.fetch(descriptor)
        } catch {
            print("Price history fetch failed: \(error)")
            return []
        }
        let calendar = Calendar.current
        var cheapestByDay: [Date: Double] = [:]
        for snapshot in snapshots {
            let day = calendar.startOfDay(for: snapshot.fetchedAt)
            cheapestByDay[day] = min(cheapestByDay[day] ?? .greatestFiniteMagnitude, snapshot.price)
        }
        return cheapestByDay
            .sorted { $0.key < $1.key }
            .map { PricePoint(date: $0.key, price: $0.value) }
    }

    // MARK: Previews

    /// A store pre-filled with mock data, for SwiftUI previews (no network).
    static func preview() -> FaresStore {
        let store = FaresStore()
        store.routes = MockData.routes
        store.fares = MockData.fares
        store.hasLoaded = true
        return store
    }
}
