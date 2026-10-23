//
//  MockData.swift
//  FlightFareTracker
//
//  Sample data for SwiftUI previews only — the app itself always shows live
//  Travelpayouts data. It mirrors what the real app shows (cheap round trips
//  from Vegas and St. George to the Americas, some on oneworld carriers) with
//  fixed prices, so previews look the same every time and need no network.
//

import Foundation

enum MockData {
    private struct Sample {
        let origin: String
        let destination: String
        let options: [(airline: String, price: Double)]
    }

    private static let samples: [Sample] = [
        Sample(origin: "LAS", destination: "LAX", options: [("F9", 55), ("WN", 98), ("AA", 160)]),
        Sample(origin: "LAS", destination: "SFO", options: [("F9", 93), ("AS", 189)]),
        Sample(origin: "LAS", destination: "DEN", options: [("F9", 79), ("UA", 149)]),
        Sample(origin: "LAS", destination: "SEA", options: [("AS", 137)]),
        Sample(origin: "LAS", destination: "CUN", options: [("AA", 365)]),
        Sample(origin: "SGU", destination: "DEN", options: [("UA", 412)]),
        Sample(origin: "SGU", destination: "DFW", options: [("AA", 455)]),
    ]

    static let routes: [Route] = samples.map { Route(origin: $0.origin, destination: $0.destination) }

    static let fares: [Fare] = {
        let now = Date()
        var result: [Fare] = []
        for sample in samples {
            let routeId = Route(origin: sample.origin, destination: sample.destination).id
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
                        departureDate: "2026-11-13",
                        returnDate: "2026-11-16",
                        fetchedAt: now,
                        seenOn: now
                    )
                )
            }
        }
        return result
    }()
}
