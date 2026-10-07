//
//  ContentView.swift
//  FlightFareTracker
//
//  Main screen: the cheapest real flights out of Las Vegas (LAS), fetched live
//  from Travelpayouts. Shows a cheapest-now hero, a oneworld filter, and a
//  sorted list; tap a destination for its detail. Handles loading / error /
//  empty states, with pull-to-refresh.
//

import SwiftUI

struct ContentView: View {
    @Environment(FaresStore.self) private var store
    @State private var oneworldOnly = false

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Cheap from LAS")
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
                .refreshable { await store.load() }
                .task { if store.fares.isEmpty { await store.load() } }
        }
    }

    @ViewBuilder
    private var content: some View {
        if !store.hasLoaded || (store.isLoading && store.fares.isEmpty) {
            ProgressView("Finding cheap flights…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error = store.errorMessage, store.fares.isEmpty {
            ContentUnavailableView {
                Label("Couldn't load fares", systemImage: "wifi.exclamationmark")
            } description: {
                Text(error)
            } actions: {
                Button("Retry") { Task { await store.load() } }
            }
        } else if store.routes.isEmpty {
            ContentUnavailableView("No deals right now", systemImage: "airplane")
        } else {
            faresList
        }
    }

    private var faresList: some View {
        List {
            if let error = store.errorMessage {
                // Refresh failed but we still have earlier fares: say so, so
                // stale prices aren't mistaken for current ones.
                Section {
                    Label {
                        Text("Couldn't refresh — showing earlier prices. \(error)")
                            .font(.footnote)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
            }
            if let best = store.overallCheapest(oneworldOnly: oneworldOnly) {
                Section {
                    CheapestHero(route: best.route, fare: best.fare)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }
            Section {
                ForEach(store.routesByCheapestPrice(oneworldOnly: oneworldOnly)) { route in
                    NavigationLink(value: route) {
                        RouteRow(
                            route: route,
                            cheapest: store.cheapestFare(for: route, oneworldOnly: oneworldOnly),
                            oneworldFare: oneworldOnly ? nil : store.cheapestFare(for: route, oneworldOnly: true)
                        )
                    }
                }
            } footer: {
                if let lastUpdated = store.lastUpdated {
                    Text("Prices updated \(lastUpdated.formatted(date: .abbreviated, time: .shortened))")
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
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text(Airports.cityName(for: route.destination))
                    .font(.headline)
                if fare.isOneworld {
                    OneworldBadge()
                }
            }
            if let carrier = fare.marketingCarrier, let departure = DateDisplay.pretty(fare.departureDate) {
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
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private var accessibilityLabel: String {
        var parts = ["Cheapest right now", fare.formattedPrice, "to \(Airports.cityName(for: route.destination))"]
        if let carrier = fare.marketingCarrier { parts.append("on \(carrier)") }
        if let departure = DateDisplay.pretty(fare.departureDate) { parts.append("departs \(departure)") }
        if fare.isOneworld { parts.append("oneworld") }
        return parts.joined(separator: ", ")
    }
}

/// One row: destination city, cheapest price, and — when the cheapest isn't
/// oneworld — a hint of the cheapest oneworld option (so points are visible).
private struct RouteRow: View {
    let route: Route
    let cheapest: Fare?
    let oneworldFare: Fare?

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(Airports.cityName(for: route.destination))
                    .font(.headline)
                HStack(spacing: 6) {
                    Text(route.destination)
                        .foregroundStyle(.tertiary)
                    if let carrier = cheapest?.marketingCarrier {
                        Text(carrier).foregroundStyle(.secondary)
                    }
                }
                .font(.caption)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(cheapest?.formattedPrice ?? "—")
                    .font(.headline)
                    .monospacedDigit()
                if cheapest?.isOneworld == true {
                    OneworldBadge()
                } else if let oneworldFare {
                    Text("oneworld \(oneworldFare.formattedPrice)")
                        .font(.caption2)
                        .bold()
                        .foregroundStyle(.blue)
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint("Opens fare details")
    }

    private var accessibilityLabel: String {
        var parts = [Airports.cityName(for: route.destination)]
        if let fare = cheapest {
            parts.append("cheapest \(fare.formattedPrice)")
            if let carrier = fare.marketingCarrier { parts.append("on \(carrier)") }
            if fare.isOneworld {
                parts.append("oneworld")
            } else if let oneworldFare {
                parts.append("oneworld from \(oneworldFare.formattedPrice)")
            }
        } else {
            parts.append("no fares")
        }
        return parts.joined(separator: ", ")
    }
}

#Preview {
    ContentView()
        .environment(FaresStore.preview())
}
