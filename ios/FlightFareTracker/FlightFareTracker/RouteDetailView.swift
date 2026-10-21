//
//  RouteDetailView.swift
//  FlightFareTracker
//
//  Per-route detail: every fare we have for the route, cheapest first, with
//  carrier, travel dates, and a oneworld badge. Reached by tapping a route on
//  the main list. Reads from the shared FaresStore.
//

import SwiftUI
import Charts

struct RouteDetailView: View {
    @Environment(FaresStore.self) private var store
    let route: Route

    var body: some View {
        // Read once per render: history is a database fetch.
        let fares = store.sortedFares(for: route)
        let history = store.priceHistory(for: route)

        List {
            Section {
                if history.count >= 2 {
                    PriceHistoryChart(points: history)
                        .frame(height: 180)
                } else {
                    CollectingHistoryNote(savedDays: history.count)
                }
            } header: {
                Text("Price history")
            } footer: {
                if let lowest = history.min(by: { $0.price < $1.price }), history.count >= 2 {
                    Text("Each point is the cheapest fare to \(Airports.cityName(for: route.destination)) the app saw that day, for any travel date. Lowest: $\(Int(lowest.price)) on \(lowest.date.formatted(.dateTime.month(.abbreviated).day())).")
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

/// Shown until prices have been saved on at least two different days.
private struct CollectingHistoryNote: View {
    let savedDays: Int

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text("Collecting price history")
                    .font(.subheadline)
                    .bold()
                Text("The chart appears once prices are saved on 2 different days. Open the app on another day to add one. Saved so far: \(savedDays) \(savedDays == 1 ? "day" : "days").")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .foregroundStyle(.green)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

/// The route's real cheapest price per saved day (Swift Charts).
private struct PriceHistoryChart: View {
    let points: [PricePoint]

    var body: some View {
        Chart(points) { point in
            LineMark(
                x: .value("Date", point.date, unit: .day),
                y: .value("Price", point.price)
            )
            .foregroundStyle(.green)
            .accessibilityLabel(point.date.formatted(.dateTime.month(.abbreviated).day()))
            .accessibilityValue("\(Int(point.price)) dollars")

            PointMark(
                x: .value("Date", point.date, unit: .day),
                y: .value("Price", point.price)
            )
            .foregroundStyle(.green)
            .accessibilityHidden(true)
        }
        // Don't force the axis down to $0, or a $17 → $22 change looks flat.
        .chartYScale(domain: .automatic(includesZero: false))
        .chartYAxis {
            AxisMarks { value in
                AxisGridLine()
                AxisValueLabel {
                    if let price = value.as(Double.self) {
                        Text("$\(Int(price))")
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.month(.abbreviated).day())
            }
        }
        .accessibilityLabel("Price history, cheapest price per day, \(points.count) days")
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
                if let departure = DateDisplay.pretty(fare.departureDate) {
                    Text(departure + (DateDisplay.pretty(fare.returnDate).map { " → \($0)" } ?? ""))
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
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private var accessibilityLabel: String {
        var parts = [fare.marketingCarrier ?? "Unknown airline", fare.formattedPrice]
        if let departure = DateDisplay.pretty(fare.departureDate) { parts.append("departs \(departure)") }
        if let ret = DateDisplay.pretty(fare.returnDate) { parts.append("returns \(ret)") }
        if fare.isOneworld { parts.append("oneworld") }
        return parts.joined(separator: ", ")
    }
}

#Preview {
    NavigationStack {
        RouteDetailView(route: MockData.routes[0])
    }
    .environment(FaresStore.preview())
}
