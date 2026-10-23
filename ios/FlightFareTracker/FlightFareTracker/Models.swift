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
    var id: Int
    let routeId: Route.ID
    let price: Double
    let currency: String
    let marketingCarrier: String?
    let operatingCarrier: String?
    let isOneworld: Bool
    let departureDate: String?   // ISO "yyyy-MM-dd"
    let returnDate: String?
    let fetchedAt: Date
    /// The day someone's search found this price (the data is cached, not live).
    var seenOn: Date? = nil
    /// Opens this exact search on Aviasales to check the current price.
    var checkURL: URL? = nil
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

    /// The airport the trip leaves from (the part of routeId before "-").
    var homeAirport: HomeAirport? {
        routeId.split(separator: "-").first.flatMap { HomeAirport(code: String($0)) }
    }

    /// Nights between departure and return, or nil if either date is missing.
    var nights: Int? {
        DateDisplay.days(from: departureDate, to: returnDate)
    }

    /// "Fri, Nov 13 → Mon, Nov 16", or just the departure for a one-way.
    var tripDates: String? {
        guard let departure = DateDisplay.weekdayShort(departureDate) else { return nil }
        guard let back = DateDisplay.weekdayShort(returnDate) else { return departure }
        return "\(departure) → \(back)"
    }
}

/// What the user wants to see: which home airport, oneworld only or not, and
/// how long a trip (in nights). Every list, card, detail screen and history
/// chart applies the same filter, so they always agree.
struct FareFilter: Hashable {
    /// nil = all home airports.
    var airport: HomeAirport? = nil
    var oneworldOnly = false
    /// Allowed trip length in nights; nil = any length.
    var nights: ClosedRange<Int>? = nil

    /// Trip lengths offered in the filter (the API rarely has longer trips).
    static let nightsLimit = 0...30

    func matches(_ fare: Fare) -> Bool {
        if oneworldOnly && !fare.isOneworld { return false }
        if let airport, fare.homeAirport != airport { return false }
        if let nights {
            guard let tripNights = fare.nights, nights.contains(tripNights) else { return false }
        }
        return true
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

    private static let weekday: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("EEEMMMd")
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter
    }()

    /// "2026-11-11" → "Nov 11, 2026". Returns the input unchanged if unparseable.
    static func pretty(_ iso: String?) -> String? {
        guard let iso else { return nil }
        guard let date = parser.date(from: iso) else { return iso }
        return display.string(from: date)
    }

    private static let monthDay: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("MMMd")
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter
    }()

    /// A UTC calendar day (like Fare.seenOn) → "Oct 15".
    static func monthDay(_ date: Date) -> String {
        monthDay.string(from: date)
    }

    /// "2026-11-13" → "Fri, Nov 13". Nil if missing or unparseable.
    static func weekdayShort(_ iso: String?) -> String? {
        guard let iso, let date = parser.date(from: iso) else { return nil }
        return weekday.string(from: date)
    }

    /// Whole days between two ISO dates ("2026-11-13" → "2026-11-16" is 3).
    static func days(from start: String?, to end: String?) -> Int? {
        guard let start, let end,
              let startDate = parser.date(from: start),
              let endDate = parser.date(from: end) else { return nil }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        return utc.dateComponents([.day], from: startDate, to: endDate).day
    }
}
