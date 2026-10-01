//
//  Secrets.example.swift  — TEMPLATE, committed on purpose.
//
//  The real secrets live in `Secrets.swift` inside the app source folder
//  (FlightFareTracker/FlightFareTracker/Secrets.swift), which is git-ignored so
//  the token never reaches GitHub.
//
//  Setup on a fresh clone:
//    1. Copy this file to  FlightFareTracker/FlightFareTracker/Secrets.swift
//    2. Paste your Travelpayouts token from travelpayouts.com → Profile → API token
//    3. Build. (This template file lives outside the Xcode target, so it is not
//       compiled and won't clash with the real one.)
//

import Foundation

enum Secrets {
    /// Travelpayouts Flight Data API token (free, no card). Never commit the real value.
    static let travelpayoutsToken = "paste-your-token-here"
}
