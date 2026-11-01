//
//  Money.swift
//  FlightFareTracker
//
//  Showing prices in dollars, euros, or both. Fares always arrive and are
//  saved in US dollars (one source of truth, so lists and history never mix
//  currencies); euros are converted for display using the European Central
//  Bank's daily rate from frankfurter.dev (free, no key).
//

import Foundation
import SwiftUI

/// Which currency the user wants prices shown in.
enum PriceDisplay: String, CaseIterable, Identifiable {
    case dollars, euros, both

    var id: String { rawValue }

    var label: String {
        switch self {
        case .dollars: return "Dollars ($)"
        case .euros: return "Euros (€)"
        case .both: return "Both ($ and €)"
        }
    }

    var symbolName: String {
        switch self {
        case .dollars: return "dollarsign.circle"
        case .euros: return "eurosign.circle"
        case .both: return "banknote"
        }
    }
}

/// Currency formatting with cached formatters (they're expensive to create,
/// and prices are formatted many times per screen).
enum Money {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var formatters: [String: NumberFormatter] = [:]

    /// e.g. format(55, currency: "USD") → "$55", format(49.2, currency: "EUR") → "€49".
    static func format(_ amount: Double, currency: String) -> String {
        let code = currency.uppercased()
        lock.lock()
        defer { lock.unlock() }
        let formatter = formatters[code] ?? {
            let formatter = NumberFormatter()
            formatter.numberStyle = .currency
            formatter.currencyCode = code
            formatter.maximumFractionDigits = 0
            formatters[code] = formatter
            return formatter
        }()
        return formatter.string(from: NSNumber(value: amount)) ?? "\(Int(amount.rounded())) \(code)"
    }
}

/// Turns dollar prices into what the user asked to see.
struct PriceFormatter {
    var display: PriceDisplay = .dollars
    /// Euros per US dollar; nil until a rate has loaded at least once.
    var eurPerUSD: Double? = nil
    /// The day the rate is from, e.g. "2026-10-26".
    var rateDate: String? = nil

    /// The main price, e.g. "$55", or "€49" when showing euros.
    func primary(_ amount: Double, currency: String = "USD") -> String {
        if display == .euros, let euros = euros(amount, currency: currency) {
            return Money.format(euros, currency: "EUR")
        }
        return Money.format(amount, currency: currency)
    }

    /// The converted price shown under the main one in "Both" mode, e.g. "≈ €49".
    func secondary(_ amount: Double, currency: String = "USD") -> String? {
        guard display == .both, currency.uppercased() != "EUR",
              let euros = euros(amount, currency: currency) else { return nil }
        return "≈ " + Money.format(euros, currency: "EUR")
    }

    /// Both prices for VoiceOver, e.g. "$55, about €49".
    func spoken(_ amount: Double, currency: String = "USD") -> String {
        guard let secondary = secondary(amount, currency: currency) else { return primary(amount, currency: currency) }
        return "\(primary(amount, currency: currency)), about \(secondary.dropFirst(2))"
    }

    func primary(_ fare: Fare) -> String { primary(fare.price, currency: fare.currency) }
    func secondary(_ fare: Fare) -> String? { secondary(fare.price, currency: fare.currency) }
    func spoken(_ fare: Fare) -> String { spoken(fare.price, currency: fare.currency) }

    /// Explains the conversion, or why euros can't be shown yet.
    var note: String? {
        guard display != .dollars else { return nil }
        guard let eurPerUSD else {
            return "Euro prices need the day's exchange rate, which hasn't loaded yet, so prices are in dollars for now."
        }
        let rate = eurPerUSD.formatted(.number.precision(.fractionLength(3)))
        let day = rateDate.flatMap { DateDisplay.pretty($0) }.map { " on \($0)" } ?? ""
        return "Euros are converted from dollars at the European Central Bank rate (1 USD = €\(rate)\(day)). Your card may charge a slightly different amount."
    }

    private func euros(_ amount: Double, currency: String) -> Double? {
        switch currency.uppercased() {
        case "EUR": return amount
        case "USD": return eurPerUSD.map { amount * $0 }
        default: return nil
        }
    }
}

private struct PriceFormatterKey: EnvironmentKey {
    static let defaultValue = PriceFormatter()
}

extension EnvironmentValues {
    /// How prices are shown; set once at the top of the screen hierarchy.
    var priceFormatter: PriceFormatter {
        get { self[PriceFormatterKey.self] }
        set { self[PriceFormatterKey.self] = newValue }
    }
}

/// Fetches the daily USD → EUR rate (European Central Bank, via frankfurter.dev).
struct ExchangeRateService {
    struct Rate: Equatable {
        let eurPerUSD: Double
        let date: String
    }

    enum RateError: Error {
        case badResponse
    }

    var session: URLSession = .shared

    func usdToEur() async throws -> Rate {
        let url = URL(string: "https://api.frankfurter.dev/v1/latest?base=USD&symbols=EUR")!
        let (data, response) = try await session.data(from: url)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw RateError.badResponse
        }
        return try Self.parse(data)
    }

    /// Reads {"base":"USD","date":"2026-10-26","rates":{"EUR":0.89381}}.
    static func parse(_ data: Data) throws -> Rate {
        struct Response: Decodable {
            let base: String
            let date: String
            let rates: [String: Double]
        }
        let response = try JSONDecoder().decode(Response.self, from: data)
        guard response.base == "USD", let eur = response.rates["EUR"], eur > 0 else {
            throw RateError.badResponse
        }
        return Rate(eurPerUSD: eur, date: response.date)
    }
}
