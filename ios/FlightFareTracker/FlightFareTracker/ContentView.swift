//
//  ContentView.swift
//  FlightFareTracker
//
//  First real screen: a list of tracked routes with each route's cheapest fare
//  and a oneworld badge — the native counterpart to the web app's dashboard.
//  Reads from MockData for now.
//

import SwiftUI

struct ContentView: View {
    private let routes = MockData.routes

    var body: some View {
        NavigationStack {
            List(routes) { route in
                RouteRow(route: route, cheapest: MockData.cheapestFare(for: route))
            }
            .navigationTitle("Flight Fares")
        }
    }
}

/// One row: origin → destination, cheapest price, and a oneworld badge.
private struct RouteRow: View {
    let route: Route
    let cheapest: Fare?

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(route.origin) → \(route.destination)")
                    .font(.headline)
                if let carrier = cheapest?.marketingCarrier {
                    Text(carrier)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(cheapest?.formattedPrice ?? "—")
                    .font(.headline)
                    .monospacedDigit()
                if cheapest?.isOneworld == true {
                    Text("oneworld")
                        .font(.caption2)
                        .bold()
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.blue.opacity(0.15))
                        .foregroundStyle(.blue)
                        .clipShape(Capsule())
                }
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    ContentView()
}
