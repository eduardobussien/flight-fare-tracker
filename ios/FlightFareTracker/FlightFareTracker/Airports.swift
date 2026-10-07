//
//  Airports.swift
//  FlightFareTracker
//
//  Place lookups for display and filtering:
//  - `cityNames`: hand-picked display names (preferred, e.g. "Los Cabos").
//  - Places.json (bundled): every flightable airport and city code in the
//    Americas → [country code, city name], generated from Travelpayouts'
//    public airports/cities data. Anything not in it is outside the Americas.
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
        // Montana
        "MSO": "Missoula", "BZN": "Bozeman",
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

    /// Americas places from the bundled Places.json: code → [country, city].
    /// Loaded once, on first use.
    private static let americasPlaces: [String: [String]] = {
        guard let url = Bundle.main.url(forResource: "Places", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let places = try? JSONDecoder().decode([String: [String]].self, from: data)
        else {
            assertionFailure("Places.json missing or unreadable")
            return [:]
        }
        return places
    }()

    /// City name for a code: curated name, else the bundled data, else the code.
    static func cityName(for code: String) -> String {
        let key = code.uppercased()
        return cityNames[key] ?? americasPlaces[key]?.last ?? code
    }

    /// Whether a destination is in the US or elsewhere in the Americas
    /// (North, Central, South America and the Caribbean). If the bundled data
    /// failed to load, don't filter at all rather than show an empty list.
    static func isInAmericas(_ code: String) -> Bool {
        americasPlaces.isEmpty || americasPlaces[code.uppercased()] != nil
    }
}
