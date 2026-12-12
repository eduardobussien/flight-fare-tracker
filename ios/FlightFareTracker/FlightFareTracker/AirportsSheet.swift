//
//  AirportsSheet.swift
//  FlightFareTracker
//
//  "My airports": choose where trips start from. Saved on the phone.
//

import SwiftUI

struct AirportsSheet: View {
    /// The stored list (see HomeAirports.storageKey).
    @Binding var storage: String
    @Environment(\.dismiss) private var dismiss
    @State private var newCode = ""

    private var airports: [HomeAirport] { HomeAirports.list(from: storage) }

    /// The list as it would be after tapping Add, or nil if that isn't allowed.
    private var withNewCode: [HomeAirport]? { HomeAirports.adding(newCode, to: airports) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(airports) { airport in
                        HStack(spacing: 10) {
                            Circle()
                                .fill(HomeAirports.color(for: airport.code, in: airports))
                                .frame(width: 10, height: 10)
                                .accessibilityHidden(true)
                            Text(airport.fullName)
                            Spacer()
                            Text(airport.code)
                                .foregroundStyle(.secondary)
                        }
                        .deleteDisabled(airports.count == 1)
                    }
                    .onDelete { offsets in
                        var updated = airports
                        updated.remove(atOffsets: offsets)
                        if !updated.isEmpty { storage = HomeAirports.storage(for: updated) }
                    }
                } header: {
                    Text("Trips start from")
                } footer: {
                    Text("Swipe to remove. Keep between 1 and \(HomeAirports.limit).")
                }

                Section {
                    HStack {
                        TextField("3-letter code, e.g. SFO", text: $newCode)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .onSubmit(add)
                        Button("Add", action: add)
                            .disabled(withNewCode == nil)
                    }
                } header: {
                    Text("Add an airport")
                } footer: {
                    if airports.count >= HomeAirports.limit {
                        Text("The list is full. Remove one to add another.")
                    } else if let added = withNewCode?.last {
                        Text(added.fullName == added.code ? "Unknown code. Check it before adding." : added.fullName)
                    }
                }

                Section {
                    Button("Reset to the examples") { storage = "" }
                }
            }
            .navigationTitle("My airports")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func add() {
        guard let updated = withNewCode else { return }
        storage = HomeAirports.storage(for: updated)
        newCode = ""
    }
}

#Preview {
    AirportsSheet(storage: .constant(""))
}
