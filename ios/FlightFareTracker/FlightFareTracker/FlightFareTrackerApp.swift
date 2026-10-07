//
//  FlightFareTrackerApp.swift
//  FlightFareTracker
//
//  Created by Eduardo Bussien on 9/17/26.
//

import SwiftUI
import SwiftData

@main
struct FlightFareTrackerApp: App {
    private let container: ModelContainer
    @State private var store: FaresStore

    init() {
        let container = Self.makeContainer()
        self.container = container
        _store = State(initialValue: FaresStore(modelContext: container.mainContext))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
        }
        .modelContainer(container)
    }

    /// The on-device database for saved fare history. If it can't be opened
    /// (e.g. a corrupted store), fall back to in-memory so the app still runs
    /// with live prices — history just won't persist this session.
    private static func makeContainer() -> ModelContainer {
        do {
            return try ModelContainer(for: FareSnapshot.self)
        } catch {
            print("Persistent store unavailable, using in-memory: \(error)")
            let memoryOnly = ModelConfiguration(isStoredInMemoryOnly: true)
            // In-memory creation only fails on a programming error in the model.
            return try! ModelContainer(for: FareSnapshot.self, configurations: memoryOnly)
        }
    }
}
