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
    /// Added later (optional, so older saved rows migrate automatically).
    var returnDate: String?
    var isOneworld: Bool
    var fetchedAt: Date

    init(
        routeId: String,
        airline: String?,
        price: Double,
        currency: String,
        departureDate: String?,
        returnDate: String? = nil,
        isOneworld: Bool,
        fetchedAt: Date
    ) {
        self.routeId = routeId
        self.airline = airline
        self.price = price
        self.currency = currency
        self.departureDate = departureDate
        self.returnDate = returnDate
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
            returnDate: fare.returnDate,
            isOneworld: fare.isOneworld,
            fetchedAt: fare.fetchedAt
        )
    }
}

extension FareSnapshot {
    /// This saved row as a Fare, so FareFilter applies to history unchanged.
    var asFare: Fare {
        Fare(id: 0, routeId: routeId, price: price, currency: currency,
             marketingCarrier: airline, operatingCarrier: airline, isOneworld: isOneworld,
             departureDate: departureDate, returnDate: returnDate, fetchedAt: fetchedAt)
    }
}
