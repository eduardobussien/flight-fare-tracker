/**
 * Phase 0 dashboard.
 *
 * A Server Component that reads straight from SQLite - no live API call on page
 * load (the DB is the cache). Its job in Phase 0 is simply to prove the DB
 * reads work end to end: it lists the seeded routes and, for each, the latest
 * mock fare it finds. The real calendar / trend / cheapest-now views arrive in
 * Phase 2.
 */
import { getRoutes, getFaresForRoute, countFares } from "@/lib/repository";
import { getAirports } from "@/lib/repository";
import { isMockMode } from "@/lib/flightProvider";
import type { Fare } from "@/lib/types";

// Always render fresh from the DB; nothing here should be statically cached.
export const dynamic = "force-dynamic";

function fmtPrice(price: number, currency: string): string {
  try {
    return new Intl.NumberFormat("en-US", {
      style: "currency",
      currency,
      maximumFractionDigits: 0,
    }).format(price);
  } catch {
    return `${price} ${currency}`;
  }
}

export default function Home() {
  const routes = getRoutes();
  const airports = getAirports();
  const totalFares = countFares();
  const airportName = new Map(airports.map((a) => [a.code, a.name ?? a.code]));

  const rows = routes.map((route) => {
    const fares = getFaresForRoute(route.id);
    const latest: Fare | null = fares[0] ?? null; // getFaresForRoute is newest-first
    const cheapest = fares.reduce<Fare | null>((min, f) => {
      if (!min || f.price < min.price) return f;
      return min;
    }, null);
    return { route, count: fares.length, latest, cheapest };
  });

  return (
    <main className="mx-auto w-full max-w-4xl px-6 py-12">
      <header className="mb-8">
        <h1 className="text-3xl font-semibold tracking-tight">
          Flight Fare Tracker
        </h1>
        <p className="mt-2 text-sm text-black/60 dark:text-white/60">
          Fares near Cedar City, UT · reading from local SQLite ·{" "}
          <span className="rounded bg-amber-100 px-1.5 py-0.5 font-medium text-amber-800 dark:bg-amber-900/40 dark:text-amber-200">
            {isMockMode() ? "MOCK data (Phase 0)" : "LIVE data"}
          </span>
        </p>
      </header>

      <section className="mb-8 grid grid-cols-3 gap-4">
        <Stat label="Routes" value={routes.length} />
        <Stat label="Airports" value={airports.length} />
        <Stat label="Fare rows" value={totalFares} />
      </section>

      {routes.length === 0 ? (
        <EmptyState />
      ) : (
        <div className="overflow-hidden rounded-xl border border-black/10 dark:border-white/15">
          <table className="w-full text-sm">
            <thead className="bg-black/[0.03] text-left dark:bg-white/[0.04]">
              <tr>
                <th className="px-4 py-3 font-medium">Route</th>
                <th className="px-4 py-3 font-medium">Fares</th>
                <th className="px-4 py-3 font-medium">Cheapest</th>
                <th className="px-4 py-3 font-medium">Latest fetch</th>
              </tr>
            </thead>
            <tbody>
              {rows.map(({ route, count, latest, cheapest }) => (
                <tr
                  key={route.id}
                  className="border-t border-black/5 dark:border-white/10"
                >
                  <td className="px-4 py-3">
                    <span className="font-medium">
                      {route.origin} → {route.destination}
                    </span>
                    <span className="ml-2 text-black/50 dark:text-white/50">
                      {airportName.get(route.destination)}
                    </span>
                    {!route.active && (
                      <span className="ml-2 rounded bg-black/10 px-1.5 py-0.5 text-xs dark:bg-white/10">
                        inactive
                      </span>
                    )}
                  </td>
                  <td className="px-4 py-3 tabular-nums">{count}</td>
                  <td className="px-4 py-3 tabular-nums">
                    {cheapest ? (
                      <>
                        {fmtPrice(cheapest.price, cheapest.currency)}
                        {cheapest.isOneworld && (
                          <span className="ml-2 rounded bg-blue-100 px-1.5 py-0.5 text-xs font-medium text-blue-800 dark:bg-blue-900/40 dark:text-blue-200">
                            oneworld
                          </span>
                        )}
                      </>
                    ) : (
                      <span className="text-black/40 dark:text-white/40"> - </span>
                    )}
                  </td>
                  <td className="px-4 py-3 text-black/60 dark:text-white/60">
                    {latest
                      ? new Date(latest.fetchedAt).toLocaleString()
                      : "no fares yet"}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      <p className="mt-6 text-xs text-black/50 dark:text-white/50">
        Seed routes with <code className="font-mono">npm run db:seed</code>, then
        write mock fares with{" "}
        <code className="font-mono">npm run fetch:mock</code>. Health check at{" "}
        <a className="underline" href="/api/health">
          /api/health
        </a>
        .
      </p>
    </main>
  );
}

function Stat({ label, value }: { label: string; value: number }) {
  return (
    <div className="rounded-xl border border-black/10 px-4 py-3 dark:border-white/15">
      <div className="text-2xl font-semibold tabular-nums">{value}</div>
      <div className="text-xs text-black/60 dark:text-white/60">{label}</div>
    </div>
  );
}

function EmptyState() {
  return (
    <div className="rounded-xl border border-dashed border-black/15 px-6 py-10 text-center dark:border-white/20">
      <p className="font-medium">No routes yet.</p>
      <p className="mt-1 text-sm text-black/60 dark:text-white/60">
        Run <code className="font-mono">npm run db:seed</code> to seed routes and
        airports, then <code className="font-mono">npm run fetch:mock</code> to
        populate fares.
      </p>
    </div>
  );
}
