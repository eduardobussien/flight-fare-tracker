//
//  FaresStore.swift
//  FlightFareTracker
//
//  Observable source of truth for the UI. Loads the cheapest round trips from
//  each of the user's home airports via Travelpayouts, holds
//  the routes/fares plus loading/error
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
    /// Euros per US dollar for showing euro prices, and the day it's from.
    /// Kept between launches so euros still work offline.
    private(set) var eurPerUSD: Double?
    private(set) var rateDate: String?

    private let service: TravelpayoutsService
    private let rateService: ExchangeRateService
    private let defaults: UserDefaults
    /// Where fetched fares are saved to build real price history. Nil in
    /// previews, which then simply skip saving.
    private let modelContext: ModelContext?

    /// How many days of saved history to keep on the device.
    static let historyDays = 180

    init(
        service: TravelpayoutsService = TravelpayoutsService(),
        rateService: ExchangeRateService = ExchangeRateService(),
        modelContext: ModelContext? = nil,
        defaults: UserDefaults = .standard
    ) {
        self.service = service
        self.rateService = rateService
        self.modelContext = modelContext
        self.defaults = defaults
        let savedRate = defaults.double(forKey: Self.rateKey)
        if savedRate > 0 {
            eurPerUSD = savedRate
            rateDate = defaults.string(forKey: Self.rateDateKey)
        }
    }

    private static let rateKey = "eurPerUSD"
    private static let rateDateKey = "eurPerUSDDate"

    /// Fetch the cheapest round trips from every home airport at once.
    /// Airports that load are shown even if another fails; an airport that
    /// fails keeps its earlier prices and is named in `errorMessage`.
    /// If the airport list changes while fetching, fetches again.
    func load() async {
        // One fetch at a time: .task, pull-to-refresh, and Retry can all fire,
        // and overlapping requests would race to overwrite each other.
        guard !isLoading else { return }
        isLoading = true
        defer {
            isLoading = false
            hasLoaded = true
        }

        var airports: [HomeAirport]
        repeat {
            airports = HomeAirports.load(from: defaults)
            await fetch(airports)
        } while airports != HomeAirports.load(from: defaults)
    }

    private func fetch(_ airports: [HomeAirport]) async {
        // Airports no longer in the list disappear straight away.
        let listed = Set(airports.map(\.code))
        routes.removeAll { !listed.contains($0.origin) }
        fares.removeAll { !listed.contains($0.homeAirport?.code ?? "") }

        // The exchange rate loads alongside the fares; if it fails, the last
        // saved rate (if any) stays in use.
        let rateService = self.rateService
        async let latestRate = try? rateService.usdToEur()

        let service = self.service
        var outcomes: [HomeAirport: Result<(routes: [Route], fares: [Fare]), Error>] = [:]
        await withTaskGroup(of: (HomeAirport, Result<(routes: [Route], fares: [Fare]), Error>).self) { group in
            for airport in airports {
                group.addTask {
                    do {
                        return (airport, .success(try await service.cheapestDeals(from: airport.code)))
                    } catch {
                        return (airport, .failure(error))
                    }
                }
            }
            for await (airport, outcome) in group {
                outcomes[airport] = outcome
            }
        }

        var loaded: [HomeAirport] = []
        var freshRoutes: [Route] = []
        var freshFares: [Fare] = []
        var failures: [String] = []
        for airport in airports {
            switch outcomes[airport] {
            case .success(let result)?:
                loaded.append(airport)
                freshRoutes += result.routes
                freshFares += result.fares
            case .failure(let error)?:
                let detail = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                failures.append("\(airport.fullName): \(detail)")
            case nil:
                break
            }
        }
        errorMessage = failures.isEmpty ? nil : failures.joined(separator: "\n")
        if let rate = await latestRate {
            eurPerUSD = rate.eurPerUSD
            rateDate = rate.date
            defaults.set(rate.eurPerUSD, forKey: Self.rateKey)
            defaults.set(rate.date, forKey: Self.rateDateKey)
        }
        guard !loaded.isEmpty else { return }   // nothing loaded: keep what's on screen

        // Airports that failed this time keep showing their earlier prices.
        let loadedCodes = Set(loaded.map(\.code))
        let keptRoutes = routes.filter { !loadedCodes.contains($0.origin) }
        let keptFares = fares.filter { !loadedCodes.contains($0.homeAirport?.code ?? "") }
        routes = freshRoutes + keptRoutes
        fares = (freshFares + keptFares).enumerated().map { index, fare in
            var fare = fare
            fare.id = index + 1   // each fetch numbers from 1; keep ids unique
            return fare
        }
        lastUpdated = freshFares.first?.fetchedAt ?? Date()
        recordSnapshot(freshFares, homeAirports: loaded.map(\.code))
    }

    // MARK: History (SwiftData)

    /// Save a fetch as today's snapshot for the given home airports. Keeps one
    /// set per airport per day (a later refresh the same day replaces it, but
    /// only for airports that actually loaded) and drops days past
    /// `historyDays`, so storage stays bounded no matter how often you refresh.
    /// `homeAirports` defaults to the airports the fares come from.
    /// (Internal rather than private so the unit tests can exercise it.)
    func recordSnapshot(_ fares: [Fare], homeAirports: [String]? = nil) {
        guard let modelContext else { return }
        let airports = homeAirports ?? Array(Set(fares.compactMap { $0.homeAirport?.code }))
        let fetchedAt = fares.first?.fetchedAt ?? Date()
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: fetchedAt)
        let startOfNextDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? startOfDay
        let cutoff = calendar.date(byAdding: .day, value: -Self.historyDays, to: startOfDay) ?? startOfDay
        do {
            // Replace only this fetch's own day (not later days, in case the
            // clock or time zone moved backwards), per airport that loaded.
            for airport in airports {
                let prefix = airport + "-"
                try modelContext.delete(
                    model: FareSnapshot.self,
                    where: #Predicate {
                        $0.fetchedAt >= startOfDay && $0.fetchedAt < startOfNextDay && $0.routeId.starts(with: prefix)
                    }
                )
            }
            try modelContext.delete(model: FareSnapshot.self, where: #Predicate { $0.fetchedAt < cutoff })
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
    //
    // Every query takes the same FareFilter (airport, oneworld, trip length),
    // so the list, the cheapest-trip card and the detail screen always agree.

    /// The cheapest fare on a route that passes the filter.
    func cheapestFare(for route: Route, matching filter: FareFilter = FareFilter()) -> Fare? {
        fares
            .filter { $0.routeId == route.id && filter.matches($0) }
            .min { $0.price < $1.price }
    }

    /// All fares on a route that pass the filter, cheapest first.
    func sortedFares(for route: Route, matching filter: FareFilter = FareFilter()) -> [Fare] {
        fares.filter { $0.routeId == route.id && filter.matches($0) }.sorted { $0.price < $1.price }
    }

    /// Routes with at least one fare passing the filter, cheapest first
    /// (ties break by route id so the order is stable).
    func routesByCheapestPrice(matching filter: FareFilter = FareFilter()) -> [Route] {
        let cheapest: [(route: Route, price: Double)] = routes.compactMap { route in
            if let airport = filter.airport, route.origin != airport.code { return nil }
            return cheapestFare(for: route, matching: filter).map { (route, $0.price) }
        }
        return cheapest
            .sorted { $0.price != $1.price ? $0.price < $1.price : $0.route.id < $1.route.id }
            .map(\.route)
    }

    /// The single cheapest fare passing the filter, with its route.
    func overallCheapest(matching filter: FareFilter = FareFilter()) -> (route: Route, fare: Fare)? {
        routesByCheapestPrice(matching: filter).first.flatMap { route in
            cheapestFare(for: route, matching: filter).map { (route, $0) }
        }
    }

    /// Real price history for a route from the saved snapshots: the cheapest
    /// saved fare passing the filter on each day, oldest first. Empty without
    /// a database (previews) or before anything has been saved.
    func priceHistory(for route: Route, matching filter: FareFilter = FareFilter()) -> [PricePoint] {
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
        for snapshot in snapshots where filter.matches(snapshot.asFare) {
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
