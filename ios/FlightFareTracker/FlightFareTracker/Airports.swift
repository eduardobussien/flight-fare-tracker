//
//  Airports.swift
//  FlightFareTracker
//
//  Curated IATA code → city name lookup for display. Covers the common
//  destinations out of Las Vegas (US-heavy) plus a few international hubs;
//  unknown codes fall back to the raw code. (Travelpayouts publishes a full
//  10k-airport dataset we could bundle later for total coverage.)
//

import Foundation

enum Airports {
    static let cityNames: [String: String] = [
        // West / origin
        "LAS": "Las Vegas", "LAX": "Los Angeles", "SFO": "San Francisco",
        "SAN": "San Diego", "PHX": "Phoenix", "DEN": "Denver", "SCK": "Stockton",
        "STS": "Santa Rosa", "SEA": "Seattle", "PDX": "Portland", "SLC": "Salt Lake City",
        "OAK": "Oakland", "SMF": "Sacramento", "SJC": "San Jose", "BUR": "Burbank",
        "ONT": "Ontario", "SNA": "Santa Ana", "LGB": "Long Beach", "RNO": "Reno",
        "BOI": "Boise", "FAT": "Fresno", "PSP": "Palm Springs", "GEG": "Spokane",
        // Southwest / mountain
        "ELP": "El Paso", "TUS": "Tucson", "ABQ": "Albuquerque", "SAT": "San Antonio",
        "ELM": "Elmira",
        // Texas / central
        "DFW": "Dallas", "DAL": "Dallas", "IAH": "Houston", "HOU": "Houston",
        "AUS": "Austin", "MSP": "Minneapolis", "MCI": "Kansas City", "STL": "St. Louis",
        "OKC": "Oklahoma City", "OMA": "Omaha",
        // Midwest / east
        "ORD": "Chicago", "MDW": "Chicago", "ATL": "Atlanta", "DTW": "Detroit",
        "CLT": "Charlotte", "RDU": "Raleigh-Durham", "BNA": "Nashville",
        // Northeast
        "JFK": "New York", "LGA": "New York", "EWR": "Newark", "NYC": "New York",
        "BOS": "Boston", "DCA": "Washington", "IAD": "Washington", "PHL": "Philadelphia",
        "BWI": "Baltimore",
        // Southeast / Florida
        "MIA": "Miami", "FLL": "Fort Lauderdale", "MCO": "Orlando", "TPA": "Tampa",
        "RSW": "Fort Myers",
        // Hawaii
        "HNL": "Honolulu", "OGG": "Maui", "KOA": "Kona", "LIH": "Kauai",
        // Mexico / Caribbean
        "GDL": "Guadalajara", "PVR": "Puerto Vallarta", "SJD": "Los Cabos",
        "CUN": "Cancún", "MEX": "Mexico City", "NAS": "Nassau",
        // Canada
        "YVR": "Vancouver", "YYZ": "Toronto", "YYC": "Calgary", "YUL": "Montreal",
        // International hubs
        "LON": "London", "LHR": "London", "LGW": "London", "CDG": "Paris",
        "AMS": "Amsterdam", "FRA": "Frankfurt", "MAD": "Madrid", "BCN": "Barcelona",
        "NRT": "Tokyo", "HND": "Tokyo",
    ]

    /// City name for a code, or the code itself if unknown.
    static func cityName(for code: String) -> String {
        cityNames[code.uppercased()] ?? code
    }
}
