//
//  OneworldBadge.swift
//  FlightFareTracker
//
//  Small reusable pill shown on fares whose carrier is a oneworld member.
//  Extracted so the routes list and the route detail screen share one badge.
//

import SwiftUI

struct OneworldBadge: View {
    var body: some View {
        Text("oneworld")
            .font(.caption2)
            .bold()
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.blue.opacity(0.15))
            .foregroundStyle(.blue)
            .clipShape(Capsule())
    }
}

#Preview {
    OneworldBadge()
}
