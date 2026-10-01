//
//  FlightFareTrackerApp.swift
//  FlightFareTracker
//
//  Created by Eduardo Bussien on 9/17/26.
//

import SwiftUI

@main
struct FlightFareTrackerApp: App {
    @State private var store = FaresStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
        }
    }
}
