//
//  HomeAirport.swift
//  FlightFareTracker
//
//  The airports trips start from, each with a short label and its own color
//  so rows from different airports are easy to tell apart. (Blue is avoided:
//  it already means oneworld.)
//

import SwiftUI

enum HomeAirport: String, CaseIterable, Identifiable {
    case lasVegas = "LAS"
    case stGeorge = "SGU"
    case cedarCity = "CDC"

    var id: String { rawValue }

    /// IATA code, e.g. "LAS".
    var code: String { rawValue }

    /// Short label for tags and the filter, e.g. "Vegas".
    var shortName: String {
        switch self {
        case .lasVegas: return "Vegas"
        case .stGeorge: return "St. George"
        case .cedarCity: return "Cedar City"
        }
    }

    /// Full name for headings and VoiceOver, e.g. "Las Vegas".
    var fullName: String {
        switch self {
        case .lasVegas: return "Las Vegas"
        case .stGeorge: return "St. George"
        case .cedarCity: return "Cedar City"
        }
    }

    var color: Color {
        switch self {
        case .lasVegas: return .purple
        case .stGeorge: return .orange
        case .cedarCity: return .teal
        }
    }

    /// The home airport a route starts from, if it's one of ours.
    init?(code: String) {
        self.init(rawValue: code.uppercased())
    }
}

/// Small colored capsule naming the airport a trip leaves from.
struct HomeAirportTag: View {
    let airport: HomeAirport

    var body: some View {
        Text(airport.shortName)
            .font(.caption2)
            .bold()
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(airport.color.opacity(0.18))
            .foregroundStyle(airport.color)
            .clipShape(Capsule())
            .accessibilityLabel("from \(airport.fullName)")
    }
}
