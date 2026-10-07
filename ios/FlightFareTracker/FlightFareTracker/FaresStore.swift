//
//  FaresStore.swift
//  FlightFareTracker
//
//  Observable source of truth for the UI. Loads cheapest deals from
//  Travelpayouts and holds the resulting routes/fares plus loading/error
//  state. The query helpers (cheapest, sorted, trend, filter) live here so
//  they work identically on real data and on mock data (previews).
//

import Foundation
import Observation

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

    private let service: TravelpayoutsService

    init(service: TravelpayoutsService = TravelpayoutsService()) {
        self.service = service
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
        } catch {
            // Keep any previously loaded fares; the UI shows the error alongside.
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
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

    /// Deterministic mock price history for a route (until real history is
    /// persisted): the route's cheapest fare nudged by a gentle daily wave.
    func priceHistory(for route: Route, days: Int = 14) -> [PricePoint] {
        guard let base = cheapestFare(for: route)?.price else { return [] }
        let calendar = Calendar.current
        let today = Date()
        let phase = Double(route.id.unicodeScalars.reduce(0) { $0 + Int($1.value) })
        return stride(from: days - 1, through: 0, by: -1).compactMap { dayOffset in
            let date = calendar.date(byAdding: .day, value: -dayOffset, to: today) ?? today
            let factor = 1 + 0.18 * sin(Double(dayOffset) / 2.5 + phase)
            return PricePoint(date: date, price: (base * factor).rounded())
        }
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
