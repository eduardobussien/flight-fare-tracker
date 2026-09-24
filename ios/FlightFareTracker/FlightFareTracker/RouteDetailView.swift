//
//  RouteDetailView.swift
//  FlightFareTracker
//
//  Per-route detail: every fare we have for the route, cheapest first, with
//  carrier, travel dates, and a oneworld badge. Reached by tapping a route on
//  the main list. Reads from MockData for now.
//

import SwiftUI

struct RouteDetailView: View {
    let route: Route

    private var fares: [Fare] { MockData.sortedFares(for: route) }

    var body: some View {
        List {
            Section {
                ForEach(fares) { fare in
                    FareRow(fare: fare)
                }
            } header: {
                Text(fares.isEmpty ? "No fares yet" : "\(fares.count) fares")
            }
        }
        .navigationTitle("\(route.origin) → \(route.destination)")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// One fare: carrier + dates on the left, price + oneworld badge on the right.
private struct FareRow: View {
    let fare: Fare

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(fare.marketingCarrier ?? "—")
                    .font(.subheadline)
                    .bold()
                if let departure = fare.departureDate {
                    Text(departure + (fare.returnDate.map { " → \($0)" } ?? ""))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(fare.formattedPrice)
                    .font(.headline)
                    .monospacedDigit()
                if fare.isOneworld {
                    OneworldBadge()
                }
            }
        }
        .padding(.vertical, 2)
    }
}

#Preview {
    NavigationStack {
        RouteDetailView(route: MockData.routes[0])
    }
}
