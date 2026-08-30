/**
 * Health / DB-sanity endpoint.
 *
 * GET /api/health → JSON summary proving the server can read the SQLite DB:
 * route + airport + fare counts, provider mode, and the cheapest current fare
 * per route. Handy for the Phase 0 checkpoint without opening the UI.
 */
import { NextResponse } from "next/server";
import { getRoutes, getAirports, getFaresForRoute, countFares } from "@/lib/repository";
import { isMockMode } from "@/lib/flightProvider";

// Route Handlers aren't cached by default; be explicit since we read the DB.
export const dynamic = "force-dynamic";

export function GET() {
  const routes = getRoutes();
  const airports = getAirports();

  const routeSummaries = routes.map((route) => {
    const fares = getFaresForRoute(route.id);
    const cheapest = fares.reduce<(typeof fares)[number] | null>((min, f) => {
      if (!min || f.price < min.price) return f;
      return min;
    }, null);
    return {
      id: route.id,
      origin: route.origin,
      destination: route.destination,
      active: route.active,
      fareCount: fares.length,
      cheapest: cheapest
        ? {
            price: cheapest.price,
            currency: cheapest.currency,
            marketingCarrier: cheapest.marketingCarrier,
            isOneworld: cheapest.isOneworld,
            departureDate: cheapest.departureDate,
          }
        : null,
    };
  });

  return NextResponse.json({
    ok: true,
    providerMode: isMockMode() ? "mock" : "live",
    counts: {
      routes: routes.length,
      airports: airports.length,
      fares: countFares(),
    },
    routes: routeSummaries,
    generatedAt: new Date().toISOString(),
  });
}
