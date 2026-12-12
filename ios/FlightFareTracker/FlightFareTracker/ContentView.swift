//
//  ContentView.swift
//  FlightFareTracker
//
//  Main screen: the cheapest round trips from your home airports (editable in
//  "My airports"), fetched from Travelpayouts. Each airport has its own color;
//  a filter shows one airport or all. Includes a cheapest-trip
//  card, a oneworld toggle, loading / error / empty states, pull-to-refresh,
//  and a plain note on what the prices mean.
//

import SwiftUI

struct ContentView: View {
    @Environment(FaresStore.self) private var store
    @State private var oneworldOnly = false
    /// Selected home airport code, or "" for all. Remembered between launches.
    @AppStorage("homeAirportFilter") private var filterCode = ""
    /// The airports trips start from, comma-separated ("" = the examples).
    @AppStorage(HomeAirports.storageKey) private var airportsStorage = ""
    private var airports: [HomeAirport] { HomeAirports.list(from: airportsStorage) }
    @State private var showingAirports = false
    /// The list when the editor opened, to reload only if it changed.
    @State private var airportsBeforeEditing = ""
    /// Trip shape: length in nights and the days you leave / come back.
    /// Remembered between launches ("" days = any day).
    @AppStorage("minNights") private var minNights = 2
    @AppStorage("maxNights") private var maxNights = 14
    @AppStorage("leaveDays") private var leaveDaysStorage = ""
    @AppStorage("returnDays") private var returnDaysStorage = ""
    /// Dollars, euros, or both. Remembered between launches.
    @AppStorage("priceDisplay") private var priceDisplayRaw = PriceDisplay.both.rawValue

    private var priceFormatter: PriceFormatter {
        PriceFormatter(
            display: PriceDisplay(rawValue: priceDisplayRaw) ?? .both,
            eurPerUSD: store.eurPerUSD,
            rateDate: store.rateDate
        )
    }
    @State private var showingTripDates = false

    /// The one filter every list, card and detail screen applies.
    private var filter: FareFilter {
        let leave = Weekday.days(fromStorage: leaveDaysStorage)
        let back = Weekday.days(fromStorage: returnDaysStorage)
        return FareFilter(
            airport: airports.first { $0.code == filterCode },
            oneworldOnly: oneworldOnly,
            nights: min(minNights, maxNights)...max(minNights, maxNights),
            leaveDays: leave.count == Weekday.allCases.count ? nil : leave,
            returnDays: back.count == Weekday.allCases.count ? nil : back
        )
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Cheap trips")
                .navigationDestination(for: Route.self) { route in
                    RouteDetailView(route: route, filter: filter)
                }
                .sheet(isPresented: $showingTripDates) {
                    TripDatesSheet(
                        minNights: $minNights,
                        maxNights: $maxNights,
                        leaveDaysStorage: $leaveDaysStorage,
                        returnDaysStorage: $returnDaysStorage
                    )
                }
                .sheet(isPresented: $showingAirports, onDismiss: reloadIfAirportsChanged) {
                    AirportsSheet(storage: $airportsStorage)
                }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Menu {
                            Picker("Prices in", selection: $priceDisplayRaw) {
                                ForEach(PriceDisplay.allCases) { display in
                                    Text(display.label).tag(display.rawValue)
                                }
                            }
                        } label: {
                            Label("Prices in", systemImage: priceFormatter.display.symbolName)
                        }
                        .accessibilityLabel("Prices in \(priceFormatter.display.label)")
                    }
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
        .environment(\.priceFormatter, priceFormatter)
    }

    @ViewBuilder
    private var content: some View {
        if !store.hasLoaded || (store.isLoading && store.fares.isEmpty) {
            ProgressView("Finding cheap trips…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error = store.errorMessage, store.fares.isEmpty {
            ContentUnavailableView {
                Label("Couldn't load fares", systemImage: "wifi.exclamationmark")
            } description: {
                Text(error)
            } actions: {
                Button("Retry") { Task { await store.load() } }
                Button("My airports", action: editAirports)
            }
        } else {
            faresList
        }
    }

    private func editAirports() {
        airportsBeforeEditing = HomeAirports.storage(for: airports)
        showingAirports = true
    }

    private func reloadIfAirportsChanged() {
        guard HomeAirports.storage(for: airports) != airportsBeforeEditing else { return }
        if !airports.contains(where: { $0.code == filterCode }) { filterCode = "" }
        Task { await store.load() }
    }

    private var faresList: some View {
        let routes = store.routesByCheapestPrice(matching: filter)
        var oneworldHintFilter = filter
        oneworldHintFilter.oneworldOnly = true

        return List {
            if airports.count > 1 {
                Section {
                    Picker("Leaving from", selection: $filterCode) {
                        Text("All").tag("")
                        ForEach(airports) { airport in
                            Text(HomeAirports.filterLabel(for: airport, in: airports)).tag(airport.code)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
            }

            Section {
                Button(action: editAirports) {
                    HStack {
                        Label("My airports", systemImage: "airplane.departure")
                        Spacer()
                        Text(airports.map(\.code).joined(separator: ", "))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.trailing)
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }
                .foregroundStyle(.primary)
                .accessibilityHint("Choose the airports trips start from")

                Button {
                    showingTripDates = true
                } label: {
                    HStack {
                        Label("Trip dates", systemImage: "calendar")
                        Spacer()
                        Text(filter.tripSummary)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.trailing)
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }
                .foregroundStyle(.primary)
                .accessibilityHint("Choose trip length and which days you leave and come back")
            }

            if let error = store.errorMessage {
                // Some airport failed to refresh; others may still be current.
                Section {
                    Label {
                        Text("Couldn't refresh some prices — showing earlier ones where available.\n\(error)")
                            .font(.footnote)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
            }

            if routes.isEmpty {
                Section {
                    NoTripsNote(filter: filter)
                }
            } else {
                if let best = store.overallCheapest(matching: filter) {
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
                                cheapest: store.cheapestFare(for: route, matching: filter),
                                oneworldFare: oneworldOnly ? nil : store.cheapestFare(for: route, matching: oneworldHintFilter)
                            )
                        }
                    }
                } footer: {
                    PricesNote(lastUpdated: store.lastUpdated, currencyNote: priceFormatter.note)
                }
            }
        }
    }
}

/// What the prices are — and aren't — so cheap fares aren't misleading.
private struct PricesNote: View {
    let lastUpdated: Date?
    let currencyNote: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Round-trip prices for one adult, found in recent searches — not live quotes, so they may have changed. Budget airlines charge extra for bags and seat choice. Open a trip and tap **Check price** to see the current fare.")
            if let currencyNote {
                Text(currencyNote)
            }
            if let lastUpdated {
                Text("Prices updated \(lastUpdated.formatted(date: .abbreviated, time: .shortened))")
            }
        }
    }
}

/// Shown when nothing passes the current filter, with the likely reason.
private struct NoTripsNote: View {
    let filter: FareFilter

    var body: some View {
        let place = filter.airport?.fullName ?? "your airports"
        VStack(alignment: .leading, spacing: 4) {
            Text("No \(filter.oneworldOnly ? "oneworld " : "")round trips from \(place) for \(filter.tripSummary)")
                .font(.subheadline)
                .bold()
            Text("Try more days, a wider trip length, or another airport. The price data only includes trips people have searched recently, so small airports rarely appear.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

/// Highlight card for the single cheapest round trip in the current view.
private struct CheapestHero: View {
    let route: Route
    let fare: Fare
    @Environment(\.priceFormatter) private var prices

    private var airport: HomeAirport? { HomeAirport(code: route.origin) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("CHEAPEST ROUND TRIP")
                .font(.caption2)
                .bold()
                .foregroundStyle(.green)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(prices.primary(fare))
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
            if let converted = prices.secondary(fare) {
                Text(converted)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 6) {
                if let airport {
                    HomeAirportTag(airport: airport)
                }
                if let carrier = fare.marketingCarrier {
                    Text(carrier)
                }
                if let dates = fare.tripDates {
                    Text("· \(dates)")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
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
        var parts = ["Cheapest round trip", prices.spoken(fare)]
        if let airport { parts.append("from \(airport.fullName)") }
        parts.append("to \(Airports.cityName(for: route.destination))")
        if let carrier = fare.marketingCarrier { parts.append("on \(carrier)") }
        if let dates = fare.tripDates { parts.append(dates) }
        if fare.isOneworld { parts.append("oneworld") }
        return parts.joined(separator: ", ")
    }
}

/// One row: airport color bar and tag, destination city, trip dates, price,
/// and — when the cheapest isn't oneworld — the cheapest oneworld option.
private struct RouteRow: View {
    let route: Route
    let cheapest: Fare?
    let oneworldFare: Fare?
    @Environment(\.priceFormatter) private var prices

    private var airport: HomeAirport? { HomeAirport(code: route.origin) }
    @AppStorage(HomeAirports.storageKey) private var airportsStorage = ""

    var body: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 2)
                .fill(HomeAirports.color(for: route.origin, in: HomeAirports.list(from: airportsStorage)))
                .frame(width: 4)
            VStack(alignment: .leading, spacing: 3) {
                Text(Airports.cityName(for: route.destination))
                    .font(.headline)
                HStack(spacing: 6) {
                    if let airport {
                        HomeAirportTag(airport: airport)
                    }
                    Text(route.destination)
                        .foregroundStyle(.tertiary)
                    if let carrier = cheapest?.marketingCarrier {
                        Text(carrier).foregroundStyle(.secondary)
                    }
                }
                .font(.caption)
                if let dates = cheapest?.tripDates {
                    Text(nightsText(cheapest?.nights).map { "\(dates) · \($0)" } ?? dates)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(cheapest.map(prices.primary) ?? "—")
                    .font(.headline)
                    .monospacedDigit()
                if let converted = cheapest.flatMap(prices.secondary) {
                    Text(converted)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                if cheapest?.isOneworld == true {
                    OneworldBadge()
                } else if let oneworldFare {
                    Text("oneworld \(prices.primary(oneworldFare))")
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
        if let airport { parts.append("from \(airport.fullName)") }
        if let fare = cheapest {
            parts.append("cheapest round trip \(prices.spoken(fare))")
            if let carrier = fare.marketingCarrier { parts.append("on \(carrier)") }
            if let dates = fare.tripDates { parts.append(dates) }
            if let nights = nightsText(fare.nights) { parts.append(nights) }
            if fare.isOneworld {
                parts.append("oneworld")
            } else if let oneworldFare {
                parts.append("oneworld from \(prices.spoken(oneworldFare))")
            }
        } else {
            parts.append("no fares")
        }
        return parts.joined(separator: ", ")
    }
}

/// Pick the trip shape: quick presets, length in nights, and which days you
/// leave and come back.
private struct TripDatesSheet: View {
    @Binding var minNights: Int
    @Binding var maxNights: Int
    @Binding var leaveDaysStorage: String
    @Binding var returnDaysStorage: String
    @Environment(\.dismiss) private var dismiss

    private var leaveDays: Binding<Set<Weekday>> { daysBinding($leaveDaysStorage) }
    private var returnDays: Binding<Set<Weekday>> { daysBinding($returnDaysStorage) }

    private func daysBinding(_ storage: Binding<String>) -> Binding<Set<Weekday>> {
        Binding(
            get: { Weekday.days(fromStorage: storage.wrappedValue) },
            set: { storage.wrappedValue = Weekday.storageString($0) }
        )
    }

    private func isSelected(_ preset: TripPreset) -> Bool {
        let all = Set(Weekday.allCases)
        return minNights == preset.nights.lowerBound
            && maxNights == preset.nights.upperBound
            && leaveDays.wrappedValue == (preset.leaveDays ?? all)
            && returnDays.wrappedValue == (preset.returnDays ?? all)
    }

    private func apply(_ preset: TripPreset) {
        let all = Set(Weekday.allCases)
        minNights = preset.nights.lowerBound
        maxNights = preset.nights.upperBound
        leaveDays.wrappedValue = preset.leaveDays ?? all
        returnDays.wrappedValue = preset.returnDays ?? all
    }

    private func presetSummary(_ preset: TripPreset) -> String {
        FareFilter(nights: preset.nights, leaveDays: preset.leaveDays, returnDays: preset.returnDays).tripSummary
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Quick picks") {
                    ForEach(TripPreset.all) { preset in
                        Button {
                            apply(preset)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.name)
                                    Text(presetSummary(preset))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if isSelected(preset) {
                                    Image(systemName: "checkmark").foregroundStyle(.tint)
                                }
                            }
                        }
                        .foregroundStyle(.primary)
                        .accessibilityAddTraits(isSelected(preset) ? .isSelected : [])
                    }
                }

                Section {
                    Stepper("At least \(nightsText(minNights) ?? "")", value: $minNights, in: FareFilter.nightsLimit.lowerBound...maxNights)
                    Stepper("At most \(nightsText(maxNights) ?? "")", value: $maxNights, in: minNights...FareFilter.nightsLimit.upperBound)
                } header: {
                    Text("Trip length")
                } footer: {
                    Text("Nights away: leaving Friday and back Sunday is 2 nights.")
                }

                Section {
                    WeekdayPicker(days: leaveDays, label: "Leave on")
                } header: {
                    Text("Leave on · \(Weekday.summary(leaveDays.wrappedValue))")
                }

                Section {
                    WeekdayPicker(days: returnDays, label: "Come back on")
                } header: {
                    Text("Come back on · \(Weekday.summary(returnDays.wrappedValue))")
                } footer: {
                    Text("Days are when the flight leaves. At least one day stays selected.")
                }
            }
            .navigationTitle("Trip dates")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

/// Seven day buttons (Sun–Sat) to switch on or off, plus "Any day".
private struct WeekdayPicker: View {
    @Binding var days: Set<Weekday>
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                ForEach(Weekday.allCases, id: \.self) { day in
                    let selected = days.contains(day)
                    Button {
                        var updated = days
                        if selected { updated.remove(day) } else { updated.insert(day) }
                        if !updated.isEmpty { days = updated }   // keep at least one day
                    } label: {
                        Text(day.shortName)
                            .font(.caption)
                            .bold()
                            .frame(maxWidth: .infinity, minHeight: 32)
                            .background(selected ? Color.accentColor : Color.secondary.opacity(0.12))
                            .foregroundStyle(selected ? Color.white : Color.primary)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(day.fullName)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            Button("Any day") { days = Set(Weekday.allCases) }
                .font(.caption)
                .buttonStyle(.borderless)
                .disabled(days.count == Weekday.allCases.count)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

#Preview {
    ContentView()
        .environment(FaresStore.preview())
}
