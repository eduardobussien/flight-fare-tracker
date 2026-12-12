//
//  TravelpayoutsService.swift
//  FlightFareTracker
//
//  Talks to the Travelpayouts Flight Data API (free, cached prices). Fetches
//  the cheapest round-trip deals out of an origin (default LAS) and normalizes
//  them into the app's Route/Fare shapes. All network access lives here.
//

import Foundation

enum TravelpayoutsError: LocalizedError {
    case missingToken
    case badStatus(Int)
    case apiUnsuccessful(String?)
    case decoding(String)

    var errorDescription: String? {
        switch self {
        case .missingToken:
            return "No Travelpayouts token set. Add it to Secrets.swift."
        case .badStatus(let code):
            return "Travelpayouts returned HTTP \(code)."
        case .apiUnsuccessful(let message):
            return "Travelpayouts couldn't complete the request" + (message.map { ": \($0)" } ?? ".")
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
        let data: [Deal]?   // absent on error payloads
        let error: String?  // e.g. rate-limit / bad-token message
    }

    private struct Deal: Decodable {
        let origin: String
        let destination: String
        let departure_at: String?
        let return_at: String?
        let airline: String?
        let price: Double
        let transfers: Int?
        let link: String?   // e.g. "/search/LAS1311LAX16111?…&search_date=15102026…"
    }

    // MARK: Public API

    /// Cheapest round-trip deals out of `origin`, cheapest destination first,
    /// limited to destinations `includeDestination` accepts (the Americas).
    /// Returns matching Route/Fare arrays (Fare.routeId == Route.id, a stable
    /// "ORIGIN-DEST" key).
    func cheapestDeals(
        from origin: String = "LAS",
        currency: String = "usd",
        limit: Int = 1000,
        includeDestination: (String) -> Bool = Airports.isInAmericas
    ) async throws -> (routes: [Route], fares: [Fare]) {
        guard !token.isEmpty, token != "paste-your-token-here" else {
            throw TravelpayoutsError.missingToken
        }

        var components = URLComponents(string: "https://api.travelpayouts.com/aviasales/v3/prices_for_dates")!
        components.queryItems = [
            URLQueryItem(name: "origin", value: origin),
            URLQueryItem(name: "currency", value: currency),
            URLQueryItem(name: "one_way", value: "false"),   // round trips only
            URLQueryItem(name: "sorting", value: "price"),
            URLQueryItem(name: "limit", value: String(limit)),
        ]

        // Token goes in a header, never the URL: URLCache persists request URLs
        // to disk, and URLs show up in logs.
        var request = URLRequest(url: components.url!)
        request.setValue(token, forHTTPHeaderField: "X-Access-Token")

        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw TravelpayoutsError.badStatus(http.statusCode)
        }
        return try Self.normalize(
            data, requestedOrigin: origin, requestedCurrency: currency, includeDestination: includeDestination)
    }

    /// Turn a raw prices_for_dates response into the app's routes and fares.
    /// Pure (no network), so it can be unit-tested with fixture JSON.
    /// - Keeps the cheapest fare per (destination, airline), so a oneworld
    ///   carrier isn't dropped just because a budget carrier is cheaper there.
    /// - Drops destinations `includeDestination` rejects, and any deal without
    ///   a return date (the app shows round trips only).
    /// - Orders destinations by their cheapest fare; ties break by airport
    ///   code so the list order is stable between refreshes.
    /// - Files routes under `requestedOrigin`: the API answers with city codes
    ///   (NYC) even when asked for an airport (JFK).
    static func normalize(
        _ data: Data,
        requestedOrigin: String? = nil,
        requestedCurrency: String,
        includeDestination: (String) -> Bool,
        fetchedAt: Date = Date()
    ) throws -> (routes: [Route], fares: [Fare]) {
        let decoded: PricesResponse
        do {
            decoded = try JSONDecoder().decode(PricesResponse.self, from: data)
        } catch {
            throw TravelpayoutsError.decoding(error.localizedDescription)
        }
        guard decoded.success else { throw TravelpayoutsError.apiUnsuccessful(decoded.error) }

        var cheapestByKey: [String: Deal] = [:]
        for deal in decoded.data ?? [] where deal.return_at != nil && includeDestination(deal.destination) {
            let key = "\(deal.destination)|\(deal.airline ?? "?")"
            if let existing = cheapestByKey[key], existing.price <= deal.price { continue }
            cheapestByKey[key] = deal
        }

        let byDestination = Dictionary(grouping: cheapestByKey.values, by: { $0.destination })
        let cheapestPrice = byDestination.mapValues { deals in
            deals.map(\.price).min() ?? .greatestFiniteMagnitude
        }
        let orderedDestinations = byDestination.keys.sorted { lhs, rhs in
            let (lhsPrice, rhsPrice) = (cheapestPrice[lhs] ?? 0, cheapestPrice[rhs] ?? 0)
            return lhsPrice != rhsPrice ? lhsPrice < rhsPrice : lhs < rhs
        }

        let currencyCode = (decoded.currency ?? requestedCurrency).uppercased()
        var routes: [Route] = []
        var fares: [Fare] = []
        for destination in orderedDestinations {
            let deals = (byDestination[destination] ?? []).sorted {
                $0.price != $1.price ? $0.price < $1.price : ($0.airline ?? "") < ($1.airline ?? "")
            }
            guard let first = deals.first else { continue }
            let route = Route(origin: requestedOrigin ?? first.origin, destination: destination)
            routes.append(route)
            for deal in deals {
                fares.append(
                    Fare(
                        id: fares.count + 1,
                        routeId: route.id,
                        price: deal.price,
                        currency: currencyCode,
                        marketingCarrier: deal.airline,
                        operatingCarrier: deal.airline,
                        isOneworld: Oneworld.isOneworldFare(marketing: deal.airline, operating: deal.airline),
                        departureDate: deal.departure_at.map { String($0.prefix(10)) },
                        returnDate: deal.return_at.map { String($0.prefix(10)) },
                        fetchedAt: fetchedAt,
                        seenOn: deal.link.flatMap(Self.searchDate(fromLink:)),
                        checkURL: deal.link.flatMap { URL(string: "https://www.aviasales.com" + $0) }
                    )
                )
            }
        }
        return (routes, fares)
    }

    /// The day the price was found, from the link's `search_date=DDMMYYYY`.
    static func searchDate(fromLink link: String) -> Date? {
        guard let value = URLComponents(string: "https://x" + link)?
            .queryItems?.first(where: { $0.name == "search_date" })?.value,
              value.count == 8,
              let day = Int(value.prefix(2)),
              let month = Int(value.dropFirst(2).prefix(2)),
              let year = Int(value.suffix(4)) else { return nil }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        return utc.date(from: DateComponents(year: year, month: month, day: day))
    }
}
