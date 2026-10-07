//
//  FareSnapshot.swift
//  FlightFareTracker
//
//  One saved fare from one fetch, stored on the device with SwiftData. Over
//  days these build up the real price history that the trend chart will plot
//  (the iOS counterpart of the web app's `fares` table). FaresStore keeps at
//  most one snapshot set per day and prunes old days.
//

import Foundation
import SwiftData

@Model
final class FareSnapshot {
    /// Stable route key, e.g. "LAS-LAX" (matches Route.id).
    var routeId: String
    var airline: String?
    var price: Double
    var currency: String
    var departureDate: String?   // ISO "yyyy-MM-dd"
    var isOneworld: Bool
    var fetchedAt: Date

    init(
        routeId: String,
        airline: String?,
        price: Double,
        currency: String,
        departureDate: String?,
        isOneworld: Bool,
        fetchedAt: Date
    ) {
        self.routeId = routeId
        self.airline = airline
        self.price = price
        self.currency = currency
        self.departureDate = departureDate
        self.isOneworld = isOneworld
        self.fetchedAt = fetchedAt
    }

    convenience init(fare: Fare) {
        self.init(
            routeId: fare.routeId,
            airline: fare.marketingCarrier,
            price: fare.price,
            currency: fare.currency,
            departureDate: fare.departureDate,
            isOneworld: fare.isOneworld,
            fetchedAt: fare.fetchedAt
        )
    }
}
