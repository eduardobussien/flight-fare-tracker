//
//  Models.swift
//  FlightFareTracker
//
//  App data model, mirrored from the web app's lib/types.ts so both apps speak
//  the same shapes (routes, fares). Plain value types for now; persistence
//  (SwiftData) and networking (Travelpayouts) come later.
//

import Foundation

/// A tracked origin→destination pair. Mirrors the web app's `Route`.
struct Route: Identifiable, Hashable {
    let id: Int
    let origin: String       // IATA code, e.g. "LAS"
    let destination: String  // IATA code, e.g. "LPA"
    var active: Bool = true
}

/// A normalized fare quote. Mirrors the web app's `Fare`.
struct Fare: Identifiable, Hashable {
    let id: Int
    let routeId: Int
    let price: Double
    let currency: String
    let marketingCarrier: String?
    let operatingCarrier: String?
    let isOneworld: Bool
    let departureDate: String?   // ISO "yyyy-MM-dd"
    let returnDate: String?
    let fetchedAt: Date
}

extension Fare {
    /// Price formatted for display, e.g. "$275" or "€238".
    var formattedPrice: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSNumber(value: price)) ?? "\(Int(price)) \(currency)"
    }
}

/// One point on a route's price-trend line: the cheapest price seen on a day.
struct PricePoint: Identifiable {
    let id = UUID()
    let date: Date
    let price: Double
}
