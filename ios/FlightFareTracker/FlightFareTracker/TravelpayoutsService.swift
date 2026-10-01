//
//  TravelpayoutsService.swift
//  FlightFareTracker
//
//  Talks to the Travelpayouts Flight Data API (free, cached prices). Fetches
//  the cheapest one-way deals out of an origin (default LAS) and normalizes
//  them into the app's Route/Fare shapes. All network access lives here.
//

import Foundation

enum TravelpayoutsError: LocalizedError {
    case missingToken
    case badStatus(Int)
    case apiUnsuccessful
    case decoding(String)

    var errorDescription: String? {
        switch self {
        case .missingToken:
            return "No Travelpayouts token set. Add it to Secrets.swift."
        case .badStatus(let code):
            return "Travelpayouts returned HTTP \(code)."
        case .apiUnsuccessful:
            return "Travelpayouts reported the request was unsuccessful."
        case .decoding(let detail):
            return "Couldn't read the response: \(detail)"
        }
    }
}

struct TravelpayoutsService {
    let token: String
    let session: URLSession

    init(token: String = Secrets.travelpayoutsToken, session: URLSession = .shared) {
        self.token = token
        self.session = session
    }

    // MARK: Raw response shapes (only the fields we use)

    private struct PricesResponse: Decodable {
        let success: Bool
        let currency: String?
        let data: [Deal]
    }

    private struct Deal: Decodable {
        let origin: String
        let destination: String
        let departure_at: String?
        let return_at: String?
        let airline: String?
        let price: Double
        let transfers: Int?
    }

    // MARK: Public API

    /// Cheapest one-way deal per destination out of `origin`, cheapest first.
    /// Returns matching Route/Fare arrays (Route.id == Fare.routeId).
    func cheapestDeals(
        from origin: String = "LAS",
        currency: String = "usd",
        limit: Int = 1000
    ) async throws -> (routes: [Route], fares: [Fare]) {
        guard !token.isEmpty, token != "paste-your-token-here" else {
            throw TravelpayoutsError.missingToken
        }

        var components = URLComponents(string: "https://api.travelpayouts.com/aviasales/v3/prices_for_dates")!
        components.queryItems = [
            URLQueryItem(name: "origin", value: origin),
            URLQueryItem(name: "currency", value: currency),
            URLQueryItem(name: "one_way", value: "true"),
            URLQueryItem(name: "sorting", value: "price"),
            URLQueryItem(name: "limit", value: String(limit)),
            URLQueryItem(name: "token", value: token),
        ]

        let (data, response) = try await session.data(from: components.url!)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw TravelpayoutsError.badStatus(http.statusCode)
        }

        let decoded: PricesResponse
        do {
            decoded = try JSONDecoder().decode(PricesResponse.self, from: data)
        } catch {
            throw TravelpayoutsError.decoding(error.localizedDescription)
        }
        guard decoded.success else { throw TravelpayoutsError.apiUnsuccessful }

        // Keep the cheapest deal per (destination, airline), so a oneworld
        // carrier isn't discarded just because a budget carrier is cheaper on
        // the same route.
        var cheapestByKey: [String: Deal] = [:]
        for deal in decoded.data {
            let key = "\(deal.destination)|\(deal.airline ?? "?")"
            if let existing = cheapestByKey[key], existing.price <= deal.price { continue }
            cheapestByKey[key] = deal
        }

        // Group by destination; order destinations by their cheapest fare.
        let byDestination = Dictionary(grouping: cheapestByKey.values, by: { $0.destination })
        let orderedDestinations = byDestination.keys.sorted { lhs, rhs in
            let lhsMin = byDestination[lhs]?.map(\.price).min() ?? .greatestFiniteMagnitude
            let rhsMin = byDestination[rhs]?.map(\.price).min() ?? .greatestFiniteMagnitude
            return lhsMin < rhsMin
        }

        let currencyCode = (decoded.currency ?? currency).uppercased()
        let now = Date()
        var routes: [Route] = []
        var fares: [Fare] = []
        var fareId = 1
        for (index, destination) in orderedDestinations.enumerated() {
            let deals = (byDestination[destination] ?? []).sorted { $0.price < $1.price }
            guard let first = deals.first else { continue }
            let routeId = index + 1
            routes.append(Route(id: routeId, origin: first.origin, destination: destination))
            for deal in deals {
                fares.append(
                    Fare(
                        id: fareId,
                        routeId: routeId,
                        price: deal.price,
                        currency: currencyCode,
                        marketingCarrier: deal.airline,
                        operatingCarrier: deal.airline,
                        isOneworld: Oneworld.isOneworldFare(marketing: deal.airline, operating: deal.airline),
                        departureDate: deal.departure_at.map { String($0.prefix(10)) },
                        returnDate: deal.return_at.map { String($0.prefix(10)) },
                        fetchedAt: now
                    )
                )
                fareId += 1
            }
        }
        return (routes, fares)
    }
}
