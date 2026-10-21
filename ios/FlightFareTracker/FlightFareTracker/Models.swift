//
//  Models.swift
//  FlightFareTracker
//
//  The app's core value types: Route, Fare, PricePoint, plus date
//  formatting. Shapes mirror the web app's lib/types.ts. Live fares arrive
//  via TravelpayoutsService; saved history lives in FareSnapshot (SwiftData).
//

import Foundation

/// A tracked origin→destination pair. Mirrors the web app's `Route`.
struct Route: Identifiable, Hashable {
    let origin: String       // IATA code, e.g. "LAS"
    let destination: String  // IATA code, e.g. "LAX"
    var active: Bool = true

    /// Stable identity derived from the pair itself (e.g. "LAS-LAX"), so it
    /// survives refetches and reordering — never a list position.
    var id: String { "\(origin)-\(destination)" }
}

/// A normalized fare quote. Mirrors the web app's `Fare`.
struct Fare: Identifiable, Hashable {
    let id: Int
    let routeId: Route.ID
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

/// Formats the app's ISO date strings ("yyyy-MM-dd") for display, e.g.
/// "Nov 11, 2026". Formatters are cached (they're expensive to create).
enum DateDisplay {
    private static let parser: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter
    }()

    private static let display: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        // Must match the parser: these are calendar dates, not instants. In
        // the device zone, UTC midnight would render as the previous day.
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter
    }()

    /// "2026-11-11" → "Nov 11, 2026". Returns the input unchanged if unparseable.
    static func pretty(_ iso: String?) -> String? {
        guard let iso else { return nil }
        guard let date = parser.date(from: iso) else { return iso }
        return display.string(from: date)
    }
}
