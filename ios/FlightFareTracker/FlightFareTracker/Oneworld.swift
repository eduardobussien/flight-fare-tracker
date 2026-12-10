//
//  Oneworld.swift
//  FlightFareTracker
//
//  oneworld alliance membership, mirrored from the web app's lib/oneworld.ts.
//  The owner earns oneworld points (Iberia), so fares are flagged at ingest by
//  matching their carrier codes against this one maintained list.
//

import Foundation

enum Oneworld {
    /// Member carriers by IATA airline code.
    static let carriers: [String: String] = [
        "AA": "American Airlines",
        "BA": "British Airways",
        "IB": "Iberia",
        "AY": "Finnair",
        "QR": "Qatar Airways",
        "CX": "Cathay Pacific",
        "JL": "Japan Airlines",
        "QF": "Qantas",
        "MH": "Malaysia Airlines",
        "RJ": "Royal Jordanian",
        "AS": "Alaska Airlines",
        "UL": "SriLankan Airlines",
        "FJ": "Fiji Airways",
        "AT": "Royal Air Maroc",
        "WY": "Oman Air",            // joined 2025
        "HA": "Hawaiian Airlines",   // joined April 2026
    ]

    private static let codes = Set(carriers.keys)

    /// Is this carrier code a oneworld member? Tolerant of casing/whitespace.
    static func isMember(_ code: String?) -> Bool {
        guard let code = code?.trimmingCharacters(in: .whitespaces).uppercased(),
              !code.isEmpty else { return false }
        return codes.contains(code)
    }

    /// A fare counts as oneworld if *either* carrier is a member.
    static func isOneworldFare(marketing: String?, operating: String?) -> Bool {
        isMember(marketing) || isMember(operating)
    }
}
