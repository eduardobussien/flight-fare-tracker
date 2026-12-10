//
//  LookupTests.swift
//  FlightFareTrackerTests
//
//  Pure lookups: date formatting, the Americas filter, city names, oneworld.
//  Tests run inside the app (TEST_HOST), so the bundled Places.json is loaded.
//

import Testing
@testable import FlightFareTracker

struct DateDisplayTests {
    @Test func calendarDateIsNotShiftedADay() {
        // Regression: formatting in the device zone turned UTC midnight into
        // the previous day west of UTC ("2026-01-01" showed as Dec 31, 2025).
        let shown = DateDisplay.pretty("2026-01-01")
        #expect(shown?.contains("2026") == true)
        #expect(shown?.contains("Dec") == false)
        #expect(DateDisplay.pretty("2026-11-11")?.contains("11") == true)
    }

    @Test func nilAndUnparseableInputs() {
        #expect(DateDisplay.pretty(nil) == nil)
        #expect(DateDisplay.pretty("not-a-date") == "not-a-date")
    }
}

struct AirportsTests {
    @Test(arguments: ["LAX", "JFK", "HNL", "SJU", "CUN", "YVR", "GRU", "lax"])
    func americasDestinationsAreKept(_ code: String) {
        #expect(Airports.isInAmericas(code))
    }

    @Test(arguments: ["MOW", "BKK", "DXB", "LHR", "IST", "FRA"])
    func destinationsOutsideTheAmericasAreDropped(_ code: String) {
        #expect(!Airports.isInAmericas(code))
    }

    @Test func cityNamesPreferCuratedThenBundledThenCode() {
        #expect(Airports.cityName(for: "SJD") == "Los Cabos")   // curated beats "San Jose Del Cabo"
        #expect(Airports.cityName(for: "BDL") == "Hartford")    // only in the bundled data
        #expect(Airports.cityName(for: "ZZZ") == "ZZZ")         // unknown → the code itself
    }
}

struct OneworldTests {
    @Test func eitherCarrierCounts() {
        #expect(Oneworld.isOneworldFare(marketing: "AA", operating: nil))
        #expect(Oneworld.isOneworldFare(marketing: "DL", operating: "AS"))
        #expect(!Oneworld.isOneworldFare(marketing: "F9", operating: "F9"))
        #expect(!Oneworld.isOneworldFare(marketing: nil, operating: nil))
    }

    @Test func toleratesCasingAndWhitespace() {
        #expect(Oneworld.isMember(" ib "))
        #expect(!Oneworld.isMember(""))
    }

    /// Same 16 members as the web app's lib/oneworld.ts, incl. the newest ones.
    @Test func listMatchesCurrentMembers() {
        #expect(Oneworld.carriers.count == 16)
        #expect(Oneworld.isMember("HA"))   // Hawaiian, joined 2026
        #expect(Oneworld.isMember("WY"))   // Oman Air, joined 2025
        #expect(Oneworld.isMember("AT"))   // Royal Air Maroc
    }
}
