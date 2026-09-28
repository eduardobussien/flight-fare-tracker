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
    @State private var oneworldOnly = false

    private var routes: [Route] {
        MockData.routesByCheapestPrice(oneworldOnly: oneworldOnly)
    }

    var body: some View {
        NavigationStack {
            List {
                if let best = MockData.overallCheapest(oneworldOnly: oneworldOnly) {
                    Section {
                        CheapestHero(route: best.route, fare: best.fare)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                }
                Section {
                    ForEach(routes) { route in
                        NavigationLink(value: route) {
                            RouteRow(
                                route: route,
                                cheapest: MockData.cheapestFare(for: route, oneworldOnly: oneworldOnly)
                            )
                        }
                    }
                }
            }
            .navigationTitle("Flight Fares")
            .navigationDestination(for: Route.self) { route in
                RouteDetailView(route: route)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Toggle(isOn: $oneworldOnly) {
                        Label("oneworld", systemImage: "airplane.circle")
                    }
                    .toggleStyle(.button)
                }
            }
        }
    }
}

/// Highlight card for the single cheapest fare across all routes.
private struct CheapestHero: View {
    let route: Route
    let fare: Fare

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("CHEAPEST RIGHT NOW")
                .font(.caption2)
                .bold()
                .foregroundStyle(.green)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(fare.formattedPrice)
                    .font(.largeTitle)
                    .bold()
                    .monospacedDigit()
                Text("\(route.origin) → \(route.destination)")
                    .font(.headline)
                if fare.isOneworld {
                    OneworldBadge()
                }
            }
            if let carrier = fare.marketingCarrier, let departure = fare.departureDate {
                Text("\(carrier) · depart \(departure)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.green.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal)
        .padding(.vertical, 8)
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
                    OneworldBadge()
                }
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    ContentView()
}
