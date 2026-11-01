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
    @Environment(\.priceFormatter) private var prices
    let route: Route
    /// The same filter as the list (airport, oneworld, trip length).
    var filter = FareFilter()

    /// e.g. "Vegas → Los Angeles".
    private var title: String {
        let from = HomeAirport(code: route.origin)?.shortName ?? route.origin
        return "\(from) → \(Airports.cityName(for: route.destination))"
    }

    var body: some View {
        // Read once per render: history is a database fetch.
        let fares = store.sortedFares(for: route, matching: filter)
        let history = store.priceHistory(for: route, matching: filter)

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
                    Text("Each point is the cheapest fare to \(Airports.cityName(for: route.destination)) the app saw that day (round trips of \(filter.tripSummary)). Lowest: \(prices.primary(lowest.price)) on \(lowest.date.formatted(.dateTime.month(.abbreviated).day())).")
                }
            }

            Section {
                ForEach(fares) { fare in
                    FareRow(fare: fare)
                }
            } header: {
                Text(fares.isEmpty ? "No round trips for \(filter.tripSummary)" : "\(fares.count) round \(fares.count == 1 ? "trip" : "trips") · \(filter.tripSummary)")
            }
        }
        .navigationTitle(title)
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
    @Environment(\.priceFormatter) private var prices

    var body: some View {
        Chart(points) { point in
            LineMark(
                x: .value("Date", point.date, unit: .day),
                y: .value("Price", point.price)
            )
            .foregroundStyle(.green)
            .accessibilityLabel(point.date.formatted(.dateTime.month(.abbreviated).day()))
            .accessibilityValue(prices.spoken(point.price))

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
                        Text(prices.primary(price))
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
    @Environment(\.priceFormatter) private var prices

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(fare.marketingCarrier ?? "—")
                        .font(.subheadline)
                        .bold()
                    if let dates = fare.tripDates {
                        Text(nightsText(fare.nights).map { "\(dates) · \($0)" } ?? dates)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text(prices.primary(fare))
                        .font(.headline)
                        .monospacedDigit()
                    if let converted = prices.secondary(fare) {
                        Text(converted)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if fare.isOneworld {
                        OneworldBadge()
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityLabel)

            HStack {
                if let seenOn = fare.seenOn {
                    Text("Price seen \(DateDisplay.monthDay(seenOn))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if let url = fare.checkURL {
                    Link(destination: url) {
                        Text("Check price \(Image(systemName: "arrow.up.right"))")
                            .font(.caption)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityHint("Opens this search on Aviasales to see the current price")
                }
            }
        }
        .padding(.vertical, 2)
    }

    private var accessibilityLabel: String {
        var parts = [fare.marketingCarrier ?? "Unknown airline", "round trip \(prices.spoken(fare))"]
        if let dates = fare.tripDates { parts.append(dates) }
        if let nights = nightsText(fare.nights) { parts.append(nights) }
        if fare.isOneworld { parts.append("oneworld") }
        if let seenOn = fare.seenOn { parts.append("price seen \(DateDisplay.monthDay(seenOn))") }
        return parts.joined(separator: ", ")
    }
}

#Preview {
    NavigationStack {
        RouteDetailView(route: MockData.routes[0])
    }
    .environment(FaresStore.preview())
}
