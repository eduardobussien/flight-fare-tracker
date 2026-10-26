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

/// A day of the week. Raw values match Calendar's weekday numbers
/// (Sunday = 1), and `allCases` runs Sunday-first, the US convention.
enum Weekday: Int, CaseIterable, Hashable, Comparable {
    case sunday = 1, monday, tuesday, wednesday, thursday, friday, saturday

    var shortName: String {
        ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][rawValue - 1]
    }

    var fullName: String {
        ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][rawValue - 1]
    }

    static func < (lhs: Weekday, rhs: Weekday) -> Bool { lhs.rawValue < rhs.rawValue }

    /// The weekday of an ISO calendar date ("2026-11-13" → .friday), in UTC
    /// so it never shifts with the device's time zone.
    init?(isoDate: String?) {
        guard let isoDate, let value = DateDisplay.weekdayNumber(isoDate) else { return nil }
        self.init(rawValue: value)
    }

    /// Days for saving in settings, e.g. "6,7". "" means every day.
    static func storageString(_ days: Set<Weekday>) -> String {
        days.count == allCases.count ? "" : days.sorted().map { String($0.rawValue) }.joined(separator: ",")
    }

    /// Back from `storageString`; "" (or nothing valid) means every day.
    static func days(fromStorage string: String) -> Set<Weekday> {
        let days = Set(string.split(separator: ",").compactMap { Int($0).flatMap(Weekday.init(rawValue:)) })
        return days.isEmpty ? Set(allCases) : days
    }

    /// "Fri/Sat", or "any day" when every day is allowed.
    static func summary(_ days: Set<Weekday>?) -> String {
        guard let days, days.count < allCases.count else { return "any day" }
        return days.sorted().map(\.shortName).joined(separator: "/")
    }
}

/// What the user wants to see: which home airport, oneworld only or not, how
/// long a trip (in nights), and which days it leaves and returns. Every list,
/// card, detail screen and history chart applies the same filter, so they
/// always agree.
struct FareFilter: Hashable {
    /// nil = all home airports.
    var airport: HomeAirport? = nil
    var oneworldOnly = false
    /// Allowed trip length in nights; nil = any length.
    var nights: ClosedRange<Int>? = nil
    /// Days the outbound flight may leave; nil = any day.
    var leaveDays: Set<Weekday>? = nil
    /// Days the return flight may leave; nil = any day.
    var returnDays: Set<Weekday>? = nil

    /// Trip lengths offered in the filter (the API rarely has longer trips).
    static let nightsLimit = 0...30

    func matches(_ fare: Fare) -> Bool {
        if oneworldOnly && !fare.isOneworld { return false }
        if let airport, fare.homeAirport != airport { return false }
        if let nights {
            guard let tripNights = fare.nights, nights.contains(tripNights) else { return false }
        }
        if let leaveDays {
            guard let day = Weekday(isoDate: fare.departureDate), leaveDays.contains(day) else { return false }
        }
        if let returnDays {
            guard let day = Weekday(isoDate: fare.returnDate), returnDays.contains(day) else { return false }
        }
        return true
    }

    /// Short description of the trip shape, e.g. "2–3 nights · Fri/Sat → Sun/Mon".
    var tripSummary: String {
        let length = nightsRangeText(nights)
        guard leaveDays != nil || returnDays != nil else { return length }
        return "\(length) · \(Weekday.summary(leaveDays)) → \(Weekday.summary(returnDays))"
    }
}

/// A named trip shape offered as a one-tap choice.
struct TripPreset: Identifiable {
    let name: String
    let nights: ClosedRange<Int>
    /// nil = any day.
    let leaveDays: Set<Weekday>?
    let returnDays: Set<Weekday>?

    var id: String { name }

    static let all: [TripPreset] = [
        TripPreset(name: "Weekend", nights: 2...3, leaveDays: [.friday, .saturday], returnDays: [.sunday, .monday]),
        TripPreset(name: "Long weekend", nights: 3...4, leaveDays: [.thursday, .friday], returnDays: [.sunday, .monday]),
        TripPreset(name: "About a week", nights: 5...8, leaveDays: nil, returnDays: nil),
        TripPreset(name: "Up to 2 weeks", nights: 2...14, leaveDays: nil, returnDays: nil),
    ]

    /// This preset's filter (keeping the airport and oneworld settings of `base`).
    func applied(to base: FareFilter) -> FareFilter {
        var filter = base
        filter.nights = nights
        filter.leaveDays = leaveDays
        filter.returnDays = returnDays
        return filter
    }
}

/// "2–14 nights", "3 nights" or "any length".
func nightsRangeText(_ range: ClosedRange<Int>?) -> String {
    guard let range else { return "any length" }
    if range.lowerBound == range.upperBound { return nightsText(range.lowerBound) ?? "" }
    return "\(range.lowerBound)–\(range.upperBound) nights"
}

/// "3 nights", "1 night", or nil.
func nightsText(_ nights: Int?) -> String? {
    guard let nights else { return nil }
    return nights == 1 ? "1 night" : "\(nights) nights"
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

    /// Weekday number (Sunday = 1) of an ISO date, computed in UTC.
    static func weekdayNumber(_ iso: String) -> Int? {
        guard let date = parser.date(from: iso) else { return nil }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        return utc.component(.weekday, from: date)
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
