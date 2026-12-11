/**
 * Phase 2 dashboard.
 *
 * A Server Component that reads accumulated history straight from SQLite (the
 * DB is the cache - no live API call on page load). It surfaces the three
 * Phase 2 views over whatever fares are stored (mock today, real once a
 * provider is wired): a "cheapest right now" highlight, per-route cheapest
 * fares with the oneworld flag, a fare calendar (cheapest by departure
 * date), and a price-trend chart per route.
 */
import {
  getRoutes,
  getAirports,
  getCheapestFareForRoute,
  getLatestFaresForRoute,
  getPriceHistoryForRoute,
  countFares,
} from "@/lib/repository";
import { isMockMode } from "@/lib/flightProvider";
import type { Fare, PricePoint } from "@/lib/types";
import PriceTrendSparkline from "@/app/components/PriceTrendSparkline";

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

/** "2026-11-09" → "Nov 9". Falls back to the raw string if unparseable. */
function fmtDay(iso: string | null): string {
  if (!iso) return "—";
  const d = new Date(iso + "T00:00:00Z");
  if (Number.isNaN(d.getTime())) return iso;
  return d.toLocaleDateString("en-US", {
    month: "short",
    day: "numeric",
    timeZone: "UTC",
  });
}

/** Cheapest fare per departure date, from a route's latest fetch. */
function calendarFromLatest(fares: Fare[]): Array<{ date: string; fare: Fare }> {
  const byDate = new Map<string, Fare>();
  for (const f of fares) {
    if (!f.departureDate) continue;
    const current = byDate.get(f.departureDate);
    if (!current || f.price < current.price) byDate.set(f.departureDate, f);
  }
  return [...byDate.entries()]
    .sort((a, b) => (a[0] < b[0] ? -1 : 1))
    .map(([date, fare]) => ({ date, fare }));
}

export default function Home() {
  // Only the routes in the current airport list (see lib/seedData.ts).
  const routes = getRoutes(true);
  const airports = getAirports();
  const totalFares = countFares();
  const airportName = new Map(airports.map((a) => [a.code, a.name ?? a.code]));
  const airportsInUse = new Set(routes.flatMap((r) => [r.origin, r.destination]));

  const rows = routes.map((route) => {
    const cheapest = getCheapestFareForRoute(route.id);
    const latest = getLatestFaresForRoute(route.id);
    return {
      route,
      cheapest,
      calendar: calendarFromLatest(latest),
      history: getPriceHistoryForRoute(route.id),
      latestFetchedAt: latest[0]?.fetchedAt ?? null,
    };
  });

  // The single best fare across every route right now (drives the hero).
  const overall = rows
    .filter((r) => r.cheapest)
    .sort((a, b) => a.cheapest!.price - b.cheapest!.price)[0];

  const hasFares = totalFares > 0;

  return (
    <main className="mx-auto w-full max-w-5xl px-6 py-12">
      <header className="mb-8">
        <h1 className="text-3xl font-semibold tracking-tight">
          Flight Fare Tracker
        </h1>
        <p className="mt-2 text-sm text-black/60 dark:text-white/60">
          Round-trip fares for your airport list · reading from local SQLite ·{" "}
          <span className="rounded bg-amber-100 px-1.5 py-0.5 font-medium text-amber-800 dark:bg-amber-900/40 dark:text-amber-200">
            {isMockMode() ? "MOCK data (Phase 0)" : "LIVE data"}
          </span>
        </p>
      </header>

      <section className="mb-8 grid grid-cols-2 gap-4 sm:grid-cols-4">
        <Stat label="Routes" value={routes.length} />
        <Stat label="Airports" value={airportsInUse.size} />
        <Stat label="Fare rows" value={totalFares} />
        <Stat
          label="Cheapest now"
          value={
            overall?.cheapest
              ? fmtPrice(overall.cheapest.price, overall.cheapest.currency)
              : "—"
          }
        />
      </section>

      {!hasFares ? (
        <EmptyState />
      ) : (
        <>
          {overall?.cheapest && (
            <CheapestHero
              origin={overall.route.origin}
              destination={overall.route.destination}
              destinationName={airportName.get(overall.route.destination) ?? ""}
              fare={overall.cheapest}
            />
          )}

          <div className="grid gap-4 sm:grid-cols-2">
            {rows.map(({ route, cheapest, calendar, history, latestFetchedAt }) => (
              <RouteCard
                key={route.id}
                origin={route.origin}
                destination={route.destination}
                destinationName={airportName.get(route.destination) ?? ""}
                active={route.active}
                cheapest={cheapest}
                calendar={calendar}
                history={history}
                latestFetchedAt={latestFetchedAt}
              />
            ))}
          </div>
        </>
      )}

      <p className="mt-8 text-xs text-black/50 dark:text-white/50">
        Seed routes with <code className="font-mono">npm run db:seed</code>, write
        mock fares with <code className="font-mono">npm run fetch:mock</code>.
        Health check at{" "}
        <a className="underline" href="/api/health">
          /api/health
        </a>
        .
      </p>
    </main>
  );
}

function Stat({ label, value }: { label: string; value: number | string }) {
  return (
    <div className="rounded-xl border border-black/10 px-4 py-3 dark:border-white/15">
      <div className="text-2xl font-semibold tabular-nums">{value}</div>
      <div className="text-xs text-black/60 dark:text-white/60">{label}</div>
    </div>
  );
}

function OneworldBadge() {
  return (
    <span className="rounded bg-blue-100 px-1.5 py-0.5 text-xs font-medium text-blue-800 dark:bg-blue-900/40 dark:text-blue-200">
      oneworld
    </span>
  );
}

function CheapestHero({
  origin,
  destination,
  destinationName,
  fare,
}: {
  origin: string;
  destination: string;
  destinationName: string;
  fare: Fare;
}) {
  return (
    <section className="mb-8 overflow-hidden rounded-2xl border border-emerald-500/20 bg-emerald-50/60 p-6 dark:border-emerald-400/20 dark:bg-emerald-950/30">
      <div className="text-xs font-medium uppercase tracking-wide text-emerald-700 dark:text-emerald-300">
        Cheapest right now
      </div>
      <div className="mt-2 flex flex-wrap items-baseline gap-x-3 gap-y-1">
        <span className="text-4xl font-semibold tabular-nums">
          {fmtPrice(fare.price, fare.currency)}
        </span>
        <span className="text-lg font-medium">
          {origin} → {destination}
        </span>
        <span className="text-sm text-black/50 dark:text-white/50">
          {destinationName}
        </span>
        {fare.isOneworld && <OneworldBadge />}
      </div>
      <div className="mt-2 text-sm text-black/60 dark:text-white/60">
        {fare.marketingCarrier ?? "—"} · depart {fmtDay(fare.departureDate)}
        {fare.returnDate ? ` · return ${fmtDay(fare.returnDate)}` : ""}
      </div>
    </section>
  );
}

function RouteCard({
  origin,
  destination,
  destinationName,
  active,
  cheapest,
  calendar,
  history,
  latestFetchedAt,
}: {
  origin: string;
  destination: string;
  destinationName: string;
  active: boolean;
  cheapest: Fare | null;
  calendar: Array<{ date: string; fare: Fare }>;
  history: PricePoint[];
  latestFetchedAt: string | null;
}) {
  const cheapestPrice = cheapest?.price ?? null;
  return (
    <div className="rounded-xl border border-black/10 p-4 dark:border-white/15">
      <div className="flex items-start justify-between gap-3">
        <div>
          <div className="font-medium">
            {origin} → {destination}
            {!active && (
              <span className="ml-2 rounded bg-black/10 px-1.5 py-0.5 text-xs dark:bg-white/10">
                inactive
              </span>
            )}
          </div>
          <div className="text-xs text-black/50 dark:text-white/50">
            {destinationName}
          </div>
        </div>
        <div className="text-right">
          {cheapest ? (
            <>
              <div className="text-xl font-semibold tabular-nums">
                {fmtPrice(cheapest.price, cheapest.currency)}
              </div>
              <div className="mt-0.5 flex items-center justify-end gap-1.5 text-xs text-black/50 dark:text-white/50">
                {cheapest.marketingCarrier ?? "—"}
                {cheapest.isOneworld && <OneworldBadge />}
              </div>
            </>
          ) : (
            <div className="text-sm text-black/40 dark:text-white/40">
              no fares yet
            </div>
          )}
        </div>
      </div>

      {calendar.length > 0 && (
        <div className="mt-4">
          <div className="mb-1.5 text-xs font-medium text-black/50 dark:text-white/50">
            Cheapest by date
          </div>
          <div className="flex flex-wrap gap-1.5">
            {calendar.map(({ date, fare }) => {
              const isBest = cheapestPrice != null && fare.price === cheapestPrice;
              return (
                <div
                  key={date}
                  className={
                    "flex flex-col items-center rounded-lg border px-2.5 py-1.5 text-center " +
                    (isBest
                      ? "border-emerald-500/40 bg-emerald-50 dark:border-emerald-400/30 dark:bg-emerald-950/40"
                      : "border-black/10 dark:border-white/10")
                  }
                  title={
                    (fare.marketingCarrier ?? "") +
                    (fare.isOneworld ? " · oneworld" : "")
                  }
                >
                  <span className="text-[11px] text-black/50 dark:text-white/50">
                    {fmtDay(date)}
                  </span>
                  <span className="text-sm font-medium tabular-nums">
                    {fmtPrice(fare.price, fare.currency)}
                  </span>
                </div>
              );
            })}
          </div>
        </div>
      )}

      <div className="mt-4">
        <div className="mb-1 text-xs font-medium text-black/50 dark:text-white/50">
          Price trend
        </div>
        <PriceTrendSparkline
          data={history}
          currency={cheapest?.currency ?? "USD"}
        />
      </div>

      <div className="mt-3 text-[11px] text-black/40 dark:text-white/40">
        {latestFetchedAt
          ? `Last fetch ${new Date(latestFetchedAt).toLocaleString()}`
          : "no fetch yet"}
      </div>
    </div>
  );
}

function EmptyState() {
  return (
    <div className="rounded-xl border border-dashed border-black/15 px-6 py-10 text-center dark:border-white/20">
      <p className="font-medium">No fares yet.</p>
      <p className="mt-1 text-sm text-black/60 dark:text-white/60">
        Run <code className="font-mono">npm run db:seed</code> to seed routes and
        airports, then <code className="font-mono">npm run fetch:mock</code> to
        populate fares.
      </p>
    </div>
  );
}
