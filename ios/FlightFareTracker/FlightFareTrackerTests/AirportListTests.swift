//
//  AirportListTests.swift
//  FlightFareTrackerTests
//
//  The editable home-airport list, and FaresStore loading whatever is in it.
//  The network is faked, so no token or connection is involved.
//

import Foundation
import Testing
@testable import FlightFareTracker

struct HomeAirportListTests {
    private func codes(_ storage: String) -> [String] {
        HomeAirports.list(from: storage).map(\.code)
    }

    @Test func nothingStoredMeansTheExamples() {
        #expect(codes("") == ["LAS", "JFK", "LAX"])
        #expect(codes("??,x") == ["LAS", "JFK", "LAX"])
    }

    @Test func storedCodesAreCleanedKeptInOrderAndLimited() {
        #expect(codes("sfo, mia,SFO,12,abcd") == ["SFO", "MIA"])
        #expect(codes("AAA,BBB,CCC,DDD,EEE,FFF,GGG").count == HomeAirports.limit)
    }

    @Test func addingRejectsBadDuplicateAndOverTheLimit() {
        let list = HomeAirports.list(from: "SFO")
        #expect(HomeAirports.adding("mia", to: list)?.map(\.code) == ["SFO", "MIA"])
        #expect(HomeAirports.adding("sfo", to: list) == nil)
        #expect(HomeAirports.adding("mi", to: list) == nil)
        #expect(HomeAirports.adding("M1A", to: list) == nil)
        #expect(HomeAirports.adding("GGG", to: HomeAirports.list(from: "AAA,BBB,CCC,DDD,EEE,FFF")) == nil)
    }

    @Test func filterUsesCodesWhenNamesWouldRepeatOrNotFit() {
        let two = HomeAirports.list(from: "LAS,MIA")
        #expect(HomeAirports.filterLabel(for: two[0], in: two) == "Vegas")
        let sameCity = HomeAirports.list(from: "JFK,LGA")
        #expect(HomeAirports.filterLabel(for: sameCity[0], in: sameCity) == "JFK")
        let four = HomeAirports.list(from: "LAS,MIA,SFO,SEA")
        #expect(HomeAirports.filterLabel(for: four[0], in: four) == "LAS")
    }
}

/// Answers every Travelpayouts request with one deal from the asked origin, and
/// records which origins were asked. Other requests (exchange rate) fail.
private final class FakeFaresAPI: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var askedOrigins: [String] = []
    private static let lock = NSLock()

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url, url.host == "api.travelpayouts.com",
              let origin = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "origin" })?.value
        else {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        Self.lock.withLock { Self.askedOrigins.append(origin) }
        let body = """
        {"success": true, "currency": "usd", "data": [
          {"origin":"CITY","destination":"MIA","airline":"AA","price":100,"departure_at":"2027-01-20T10:00:00-05:00","return_at":"2027-01-26T10:00:00-05:00"}
        ]}
        """
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

@MainActor
struct AirportListLoadingTests {
    @Test func loadsTheSavedAirportsAndDropsRemovedOnes() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FakeFaresAPI.self]
        let session = URLSession(configuration: configuration)
        let suite = "airport-list-tests"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = FaresStore(
            service: TravelpayoutsService(token: "test-token", session: session),
            rateService: ExchangeRateService(session: session),
            defaults: defaults
        )

        defaults.set("SFO,SEA", forKey: HomeAirports.storageKey)
        await store.load()
        #expect(FakeFaresAPI.askedOrigins.sorted() == ["SEA", "SFO"])
        #expect(Set(store.routes.map(\.id)) == ["SFO-MIA", "SEA-MIA"])

        defaults.set("SEA", forKey: HomeAirports.storageKey)
        await store.load()
        #expect(store.routes.map(\.id) == ["SEA-MIA"])
        #expect(store.fares.map(\.routeId) == ["SEA-MIA"])
    }
}
