//
//  HomeAirport.swift
//  FlightFareTracker
//
//  The airports trips start from. The list is the user's own: edit it in the
//  app ("My airports"); it's saved on the phone, never in the code. A fresh
//  install starts with a few well-known examples. Each airport gets a color by
//  its place in the list, so rows from different airports are easy to tell
//  apart. (Blue is avoided: it already means oneworld.)
//

import SwiftUI

struct HomeAirport: Identifiable, Hashable {
    /// IATA code, e.g. "LAS".
    let code: String

    var id: String { code }

    /// nil unless `code` is three letters.
    init?(code: String) {
        let cleaned = code.trimmingCharacters(in: .whitespaces).uppercased()
        guard cleaned.count == 3, cleaned.allSatisfy({ $0.isASCII && $0.isLetter }) else { return nil }
        self.code = cleaned
    }

    /// City name for headings and VoiceOver, e.g. "Las Vegas" (or the code).
    var fullName: String { Airports.cityName(for: code) }

    /// Shorter label for tags and the filter.
    var shortName: String { code == "LAS" ? "Vegas" : fullName }
}

/// The saved list of home airports: examples, reading, editing, colors.
enum HomeAirports {
    /// What a fresh install shows.
    static let examples = ["LAS", "JFK", "LAX"]
    /// UserDefaults key; the value is comma-separated codes ("" = examples).
    static let storageKey = "homeAirports"
    /// Each airport is one request per refresh, so the list is kept short.
    static let limit = 6
    private static let colors: [Color] = [.purple, .orange, .teal, .pink, .brown, .indigo]

    /// The airports in a stored value, in order, without duplicates or junk.
    /// Falls back to the examples when nothing usable is stored.
    static func list(from storage: String) -> [HomeAirport] {
        var seen = Set<String>()
        let airports = storage.split(separator: ",")
            .compactMap { HomeAirport(code: String($0)) }
            .filter { seen.insert($0.code).inserted }
        if airports.isEmpty { return examples.compactMap { HomeAirport(code: $0) } }
        return Array(airports.prefix(limit))
    }

    static func storage(for airports: [HomeAirport]) -> String {
        airports.map(\.code).joined(separator: ",")
    }

    static func load(from defaults: UserDefaults) -> [HomeAirport] {
        list(from: defaults.string(forKey: storageKey) ?? "")
    }

    /// The list with `code` added, or nil if it isn't a new 3-letter code or
    /// the list is full.
    static func adding(_ code: String, to airports: [HomeAirport]) -> [HomeAirport]? {
        guard airports.count < limit,
              let airport = HomeAirport(code: code),
              !airports.contains(airport) else { return nil }
        return airports + [airport]
    }

    static func color(for code: String, in airports: [HomeAirport]) -> Color {
        guard let index = airports.firstIndex(where: { $0.code == code }) else { return .gray }
        return colors[index % colors.count]
    }

    /// Labels for the airport filter: city names while there's room and they're
    /// unique (JFK and LGA are both "New York"), otherwise the codes.
    static func filterLabel(for airport: HomeAirport, in airports: [HomeAirport]) -> String {
        let sameName = airports.filter { $0.shortName == airport.shortName }.count > 1
        return airports.count > 3 || sameName ? airport.code : airport.shortName
    }
}

/// Small colored capsule naming the airport a trip leaves from.
struct HomeAirportTag: View {
    let airport: HomeAirport
    @AppStorage(HomeAirports.storageKey) private var storage = ""

    var body: some View {
        let color = HomeAirports.color(for: airport.code, in: HomeAirports.list(from: storage))
        Text(airport.shortName)
            .font(.caption2)
            .bold()
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.18))
            .foregroundStyle(color)
            .clipShape(Capsule())
            .accessibilityLabel("from \(airport.fullName)")
    }
}
