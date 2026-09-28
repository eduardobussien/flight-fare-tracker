//
//  MockData.swift
//  FlightFareTracker
//
//  Deterministic mock data so the UI has something to show before networking
//  exists (mirrors the web app's Phase 0 mock provider + seed routes). Prices
//  are seeded so the list is stable between launches. Replaced by real
//  Travelpayouts data + persistence later.
//

import Foundation

enum MockData {
    /// Routes: every origin × destination near Cedar City (mirrors seedData.ts).
    static let routes: [Route] = {
        let origins = ["CDC", "SGU", "SLC", "LAS"]
        let destinations = ["LPA", "TFN"]
        var result: [Route] = []
        var id = 1
        for origin in origins {
            for destination in destinations {
                result.append(Route(id: id, origin: origin, destination: destination))
                id += 1
            }
        }
        return result
    }()

    /// Carrier pool that exercises the oneworld flag both ways (some members, some not).
    private static let carrierPool = ["IB", "BA", "AA", "AY", "DL", "UA", "WN", "U2"]

    /// Deterministic pseudo-price in 220...780 from a string seed (FNV-1a).
    private static func seededPrice(_ seed: String) -> Double {
        var hash: UInt64 = 1_469_598_103_934_665_603
        for byte in seed.utf8 {
            hash = (hash ^ UInt64(byte)) &* 1_099_511_628_211
        }
        return Double(220 + Int(hash % 561)) // 220...780
    }

    /// A couple of fares per route, with computed oneworld flags.
    static let fares: [Fare] = {
        let now = Date()
        var result: [Fare] = []
        var id = 1
        for route in routes {
            for offset in 0..<2 {
                let carrier = carrierPool[(route.id + offset) % carrierPool.count]
                let price = seededPrice("\(route.origin)-\(route.destination)-\(carrier)")
                result.append(
                    Fare(
                        id: id,
                        routeId: route.id,
                        price: price,
                        currency: "USD",
                        marketingCarrier: carrier,
                        operatingCarrier: carrier,
                        isOneworld: Oneworld.isOneworldFare(marketing: carrier, operating: carrier),
                        departureDate: "2026-11-14",
                        returnDate: "2026-11-24",
                        fetchedAt: now
                    )
                )
                id += 1
            }
        }
        return result
    }()

    /// Cheapest fare for a route, or nil if none. When `oneworldOnly` is set,
    /// only oneworld fares are considered.
    static func cheapestFare(for route: Route, oneworldOnly: Bool = false) -> Fare? {
        fares
            .filter { $0.routeId == route.id && (!oneworldOnly || $0.isOneworld) }
            .min { $0.price < $1.price }
    }

    /// All fares for a route, cheapest first.
    static func sortedFares(for route: Route) -> [Fare] {
        fares.filter { $0.routeId == route.id }.sorted { $0.price < $1.price }
    }

    /// The single cheapest fare across every route, paired with its route.
    static func overallCheapest(oneworldOnly: Bool = false) -> (route: Route, fare: Fare)? {
        routes
            .compactMap { route in
                cheapestFare(for: route, oneworldOnly: oneworldOnly).map { (route, $0) }
            }
            .min { $0.1.price < $1.1.price }
    }

    /// Routes ordered by their cheapest fare, cheapest first. Routes with no
    /// matching fare sort to the end.
    static func routesByCheapestPrice(oneworldOnly: Bool = false) -> [Route] {
        routes.sorted { lhs, rhs in
            let lhsPrice = cheapestFare(for: lhs, oneworldOnly: oneworldOnly)?.price ?? .greatestFiniteMagnitude
            let rhsPrice = cheapestFare(for: rhs, oneworldOnly: oneworldOnly)?.price ?? .greatestFiniteMagnitude
            return lhsPrice < rhsPrice
        }
    }
}
