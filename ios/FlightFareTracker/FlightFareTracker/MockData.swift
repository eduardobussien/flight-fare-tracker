//
//  MockData.swift
//  FlightFareTracker
//
//  Sample data for SwiftUI previews only — the app itself always shows live
//  Travelpayouts data. It mirrors what the real app shows (cheap one-way
//  fares out of Las Vegas to the Americas, some on oneworld carriers) with
//  fixed prices, so previews look the same every time and need no network.
//

import Foundation

enum MockData {
    /// Destination → (airline, price) options, cheapest destinations first.
    private static let samples: [(destination: String, options: [(airline: String, price: Double)])] = [
        ("LAX", [("F9", 19), ("WN", 60), ("AA", 110)]),
        ("SFO", [("F9", 22), ("AS", 137)]),
        ("PHX", [("F9", 24)]),
        ("DEN", [("F9", 39), ("UA", 89)]),
        ("SEA", [("AS", 97)]),
        ("JFK", [("B6", 129), ("AA", 152)]),
        ("HNL", [("AS", 224)]),
        ("CUN", [("AA", 265)]),
    ]

    static let routes: [Route] = samples.map { Route(origin: "LAS", destination: $0.destination) }

    static let fares: [Fare] = {
        let now = Date()
        var result: [Fare] = []
        for sample in samples {
            let routeId = Route(origin: "LAS", destination: sample.destination).id
            for option in sample.options {
                result.append(
                    Fare(
                        id: result.count + 1,
                        routeId: routeId,
                        price: option.price,
                        currency: "USD",
                        marketingCarrier: option.airline,
                        operatingCarrier: option.airline,
                        isOneworld: Oneworld.isOneworldFare(marketing: option.airline, operating: option.airline),
                        departureDate: "2026-11-14",
                        returnDate: nil,
                        fetchedAt: now
                    )
                )
            }
        }
        return result
    }()
}
