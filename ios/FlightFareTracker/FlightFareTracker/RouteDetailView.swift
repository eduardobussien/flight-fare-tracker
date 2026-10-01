//
//  RouteDetailView.swift
//  FlightFareTracker
//
//  Per-route detail: every fare we have for the route, cheapest first, with
//  carrier, travel dates, and a oneworld badge. Reached by tapping a route on
//  the main list. Reads from MockData for now.
//

import SwiftUI
import Charts

struct RouteDetailView: View {
    @Environment(FaresStore.self) private var store
    let route: Route

    private var fares: [Fare] { store.sortedFares(for: route) }
    private var history: [PricePoint] { store.priceHistory(for: route) }

    var body: some View {
        List {
            if history.count >= 2 {
                Section {
                    PriceTrendChart(points: history)
                        .frame(height: 180)
                } header: {
                    Text("Price trend (mock)")
                }
            }

            Section {
                ForEach(fares) { fare in
                    FareRow(fare: fare)
                }
            } header: {
                Text(fares.isEmpty ? "No fares yet" : "\(fares.count) fares")
            }
        }
        .navigationTitle(Airports.cityName(for: route.destination))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A simple line chart of a route's cheapest price over time (Swift Charts).
private struct PriceTrendChart: View {
    let points: [PricePoint]

    var body: some View {
        Chart(points) { point in
            LineMark(
                x: .value("Date", point.date),
                y: .value("Price", point.price)
            )
            .interpolationMethod(.catmullRom)
            .foregroundStyle(.green)

            AreaMark(
                x: .value("Date", point.date),
                y: .value("Price", point.price)
            )
            .interpolationMethod(.catmullRom)
            .foregroundStyle(.green.opacity(0.12))
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: 4)) { value in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.month(.abbreviated).day())
            }
        }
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
    .environment(FaresStore.preview())
}
