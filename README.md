# Flight Fare Tracker

[![CI](https://github.com/eduardobussien/flight-fare-tracker/actions/workflows/ci.yml/badge.svg)](https://github.com/eduardobussien/flight-fare-tracker/actions/workflows/ci.yml)

A personal tool (and portfolio piece) for finding cheap flights and watching how prices move over time. It flags **oneworld** fares, because the owner earns oneworld points with Iberia, so you can see where points are possible even when the cheapest fare is a budget airline.

The repo holds **two apps**:

| | **iOS app** (`ios/`) | **Web app** (repo root) |
|---|---|---|
| What it shows | Cheapest **round trips** from **Las Vegas, St. George and Cedar City** to the US and the rest of the Americas | Round trips for **your own airport list** (examples: Las Vegas, New York, Los Angeles → Miami, Chicago, Seattle, Cancún, London) |
| Data | **Live**, from the Travelpayouts Flight Data API | **Live** from Travelpayouts, or **mock** data (no token needed) |
| Price history | Saved on the phone (SwiftData), one snapshot per day | Saved in SQLite, one snapshot per `npm run fetch` |
| Stack | SwiftUI, Swift Charts, SwiftData (iOS 18) | Next.js 16, TypeScript, SQLite, Tailwind, Recharts |

New here? Read [docs/HOW_IT_WORKS.md](docs/HOW_IT_WORKS.md) for a beginner-friendly tour, and [docs/NEXT_STEPS.md](docs/NEXT_STEPS.md) for where work left off.

---

## Setting up on a new computer (fresh clone)

You need: **git**, a free **Travelpayouts token** (travelpayouts.com → Profile → API token; keep it in your password manager), and for the iOS app a Mac with **Xcode 16+**.

**1. Clone the repo**

```bash
git clone https://github.com/eduardobussien/flight-fare-tracker.git
cd flight-fare-tracker
```

(Or in GitHub Desktop: File → Clone repository.)

**2. Web app (Mac or Windows)**

Install Node 22 with [nvm](https://github.com/nvm-sh/nvm) (Windows: [nvm-windows](https://github.com/coreybutler/nvm-windows)). The repo's `.nvmrc` pins the version:

```bash
nvm install        # reads .nvmrc → Node 22
nvm use
npm ci             # install exact dependency versions from package-lock.json
cp .env.example .env.local   # then open .env.local and paste your token
npm run db:seed && npm run fetch && npm run backfill:mock
npm run dev        # http://localhost:3000
```

**3. iOS app (Mac only)**

```bash
cp ios/Secrets.example.swift ios/FlightFareTracker/FlightFareTracker/Secrets.swift
```

Open that new `Secrets.swift`, replace `paste-your-token-here` with your token, then open `ios/FlightFareTracker/FlightFareTracker.xcodeproj` in Xcode, pick an iPhone simulator and press Run. To run on a real iPhone, sign in with your Apple ID in Xcode → Settings → Accounts, then pick your team under the target's **Signing & Capabilities**.

**4. Check everything works**

```bash
npm run typecheck && npm run lint && npm test && npm run build
```

Both secret files (`.env.local`, `Secrets.swift`) are git-ignored. Never commit them, and never put a real token in the `.example` files.

---

## iOS app

### What it does

- **Cheap round trips from home:** the cheapest round trip to every destination in the Americas from Las Vegas (purple), St. George (orange) and Cedar City (teal), cheapest first, with each trip's dates and number of nights. A filter shows one airport or all, and a card at the top highlights the cheapest trip.
- **Trip dates filter:** only show trips you'd actually take: trip length (default 2–14 nights) plus which days you leave and come back. Quick picks: **Weekend** (Fri/Sat → Sun/Mon, 2–3 nights), **Long weekend** (Thu/Fri → Sun/Mon, 3–4 nights), **About a week**, **Up to 2 weeks**. It applies everywhere, including the price-history chart. Weekend-only views are short (roughly 15–20 Vegas destinations), because the free data only holds trips people have searched.
- **Dollars, euros, or both:** a toolbar menu switches currencies. Euros are converted from dollars at the European Central Bank's daily rate (via frankfurter.dev, free, no key); the last rate is saved so euros work offline.
- **Prices you can check:** each fare shows the day its price was seen and a **Check price** button that opens that exact search on Aviasales, because cached prices (especially budget-airline ones) can be gone by now.
- **oneworld visibility:** a destination whose cheapest fare is a budget airline also shows its cheapest oneworld option (for example `oneworld $110`). A toolbar toggle switches the whole list to oneworld-only prices.
- **Detail screen:** every airline option for a destination, with travel dates and oneworld badges.
- **Real price history:** each successful fetch is saved on the device. The detail screen charts the cheapest fare seen each day. Until two days are saved it says "Collecting price history" instead of drawing a chart.
- **Built to be solid:** loading, error and empty states; pull to refresh; an error banner if a refresh fails over older prices; VoiceOver labels on rows, cards and the chart.

### Why these airports and the Americas?

The original plan was Cedar City-area airports to the Canary Islands. Testing the free API showed it only has *cached* prices for routes people actually search: Las Vegas or Cedar City to the Canaries returned nothing. Popular routes out of Las Vegas return plenty of real fares, so the app focuses on cheap round trips to the US and the Americas. St. George and Cedar City are included because they're closest to home: St. George has a few (pricier) trips, and Cedar City usually has none, which the app says plainly instead of showing an empty list.

### How it works

```
TravelpayoutsService  → fetches cheapest round trips from LAS, SGU and CDC (token in a header)
        │                keeps the cheapest fare per destination + airline,
        │                drops destinations outside the Americas (Places.json)
        ▼
FaresStore (@Observable) → loads all airports at once; one failing doesn't hide the others
        │                  saves each fetch as today's FareSnapshot rows (SwiftData)
        ▼
ContentView / RouteDetailView → list, filter, detail, history chart
```

Things worth knowing about the data:

- **Prices are cached, not live quotes.** Travelpayouts reports prices people recently found (the app shows the day). A fare may no longer be bookable at that price; **Check price** shows the current one. Budget airlines (Frontier, Allegiant…) charge extra for bags and seats.
- **Round trips only.** Fares without a return date are dropped. Occasionally the return flight leaves from a different airport in the same area (e.g. Santa Ana instead of LAX); the Aviasales page shows the full itinerary.
- **Each fare has its own travel date.** Fares are the cheapest the cache has *for any date*, so two prices in the list can be for different days.
- **The history chart** plots the cheapest fare to that city the app saw on each day, for any travel date. It is not one specific flight's price over time.
- **History only grows on days the app is opened.** One snapshot per day is kept (a later refresh the same day replaces it), and days older than 180 are deleted.
- **oneworld is detected by airline code** (`Oneworld.swift`). The API returns one airline per fare, so codeshares aren't visible.

### Setup

Requires a Mac with **Xcode 16+** (iOS 18 SDK).

1. Get a free Travelpayouts token: sign up at [travelpayouts.com](https://www.travelpayouts.com) (no card needed), then **Profile → API token**.
2. Copy `ios/Secrets.example.swift` to `ios/FlightFareTracker/FlightFareTracker/Secrets.swift` and paste the token. That file is git-ignored, so the token never reaches GitHub; the project won't build without it.
3. Open `ios/FlightFareTracker/FlightFareTracker.xcodeproj`, choose an iPhone simulator, and Run.

### Tests

Unit tests (Swift Testing) live in `ios/FlightFareTracker/FlightFareTrackerTests/` and need no network or token. They cover date formatting, the Americas filter and city names, oneworld matching, turning API responses into routes and fares (from fixture JSON), and the price-history rules (against an in-memory database). Run them with **⌘U** in Xcode, or:

```bash
cd ios/FlightFareTracker
xcodebuild test -scheme FlightFareTracker -destination 'platform=iOS Simulator,name=iPhone 16'
```

### Layout

```
ios/
  Secrets.example.swift      Template for the git-ignored Secrets.swift
  tools/gen_places.py        Regenerates Places.json from Travelpayouts' public data
  FlightFareTracker/FlightFareTracker/
    FlightFareTrackerApp.swift  App entry; creates the database and the store
    TravelpayoutsService.swift  All network access + response normalization
    FaresStore.swift            UI state, saving history, all fare queries
    FareSnapshot.swift          SwiftData model: one saved fare from one fetch
    Models.swift                Route, Fare, PricePoint, date formatting
    HomeAirport.swift           Vegas / St. George / Cedar City: names, colors, tag
    Airports.swift              City names + "is this in the Americas?"
    Places.json                 Americas airport/city codes → country, city (generated)
    Money.swift                 Price display (dollars/euros/both) + daily exchange rate
    Oneworld.swift              oneworld member airlines
    ContentView.swift           Main list, airport filter, hero card, oneworld toggle
    RouteDetailView.swift       Fares for one destination + history chart
    OneworldBadge.swift         Shared oneworld pill
    MockData.swift              Fixed sample data for SwiftUI previews only
  FlightFareTracker/FlightFareTrackerTests/
    LookupTests.swift           Dates, Americas filter, city names, oneworld
    MoneyTests.swift            Dollars/euros/both, exchange-rate parsing, saved rate
    FareFilterTests.swift       Airport / oneworld / length / weekday filter, presets, history
    NormalizeTests.swift        API JSON → routes/fares (fixtures, no network)
    PriceHistoryTests.swift     Saving snapshots and reading history (in-memory)
```

---

## Web app

> **Status:** Phases 0–2 are done: SQLite storage, real fares from Travelpayouts (or mock data), and a dashboard with a cheapest-now card, per-route cheapest fares with oneworld badges, a fare calendar and a price-trend chart. Next: a oneworld toggle (Phase 3) and scheduled fetching (Phase 4).

### Setup

Requires **Node 22+** (`better-sqlite3` needs it; `.nvmrc` pins 22, and CI uses 22).

```bash
npm ci
cp .env.example .env.local   # git-ignored; paste your real token here
```

`.env.example` lists every setting with comments; the defaults (mock mode) need no token at all.

**Choose your airports** (optional) in `.env.local`, as 3-letter codes. Every "from" × "to" pair becomes a tracked route:

```
FLIGHT_ORIGINS=LAS,JFK,LAX
FLIGHT_DESTINATIONS=MIA,ORD,SEA,CUN,LHR
```

Left empty, those examples are used. After changing the list, run `npm run db:seed` again: new routes are added, and removed ones are switched off (their history is kept).

Then:

```bash
npm run db:seed        # create a route for every origin x destination in your airport list
npm run fetch          # get one set of fares for every route (mock unless FLIGHT_PROVIDER_MODE=live)
npm run backfill:mock  # optional: add 14 days of mock history so the trend chart has data
npm run dev            # http://localhost:3000  (JSON summary at /api/health)
```

**Real prices:** put your Travelpayouts token in `.env.local` and set `FLIGHT_PROVIDER_MODE=live`, then:

```bash
npm run db:seed   # live mode has its own database (data/flight-fares-live.db), so seed it once
npm run fetch     # one request per route, at most FLIGHT_MAX_CALLS_PER_RUN (20)
npm run dev
```

Prices are *cached*: what people recently found, for any travel date, not a live quote. Each `npm run fetch` adds one snapshot, so run it on different days to build the price trend. (`backfill:mock` refuses to run in live mode.)

Quality checks (the same ones CI runs):

```bash
npm run typecheck && npm run lint && npm test && npm run build
```

### Layout

```
app/
  page.tsx                 Dashboard (server component reading SQLite)
  components/PriceTrendSparkline.tsx  Trend chart (client component, Recharts)
  api/health/route.ts      GET /api/health, a JSON summary of the database
lib/
  db.ts, schema.ts         SQLite connection and the canonical schema
  repository.ts            All SQL queries
  flightProvider.ts        Provider boundary: mock fares, or real ones via travelpayouts.ts
  travelpayouts.ts         Travelpayouts API client (fetch + clean up the response)
  fetchJob.ts              The fetch loop: per-route errors, request limit
  oneworld.ts              oneworld member airlines
  seedData.ts              Your airport list (FLIGHT_ORIGINS / FLIGHT_DESTINATIONS) + example defaults
  types.ts                 Shared app shapes
  config.ts, skyscanner.ts Earlier Sky Scrapper (RapidAPI) attempt, unused (see below)
scripts/                   seed, fetchFares, backfillMock, resolveAirports
tests/                     Unit tests (node:test): oneworld, providers, Travelpayouts, airport list, fetch job, queries
```

### Note on the real-data step

A first attempt targeted Sky Scrapper on RapidAPI (`lib/config.ts`, `lib/skyscanner.ts`, `scripts/resolveAirports.ts`, and the `sky_id`/`entity_id` airport columns). It was dropped because RapidAPI requires a credit card. The plan is to use Travelpayouts instead, as the iOS app does, and to remove the Sky Scrapper code then. The iOS findings apply here too: the free data only covers routes people search, so pick popular routes for your airport list (the examples are chosen for that).

### Roadmap

- **Phase 0, Setup** ✅ Next.js + TypeScript, SQLite schema, mock provider.
- **Phase 1, Real fetch** ✅ Travelpayouts provider (`FLIGHT_PROVIDER_MODE=live`), real fares saved to SQLite.
- **Phase 2, Dashboard** ✅ cheapest-now card, fare calendar, price-trend chart.
- **Phase 3, oneworld:** oneworld toggle across the dashboard (badges already exist).
- **Phase 4, Automate:** scheduled fetch so history builds up on its own.

---

## Security

- API tokens live only in git-ignored files: `.env.local` for the web app, `Secrets.swift` for iOS.
- The web app calls providers only from the server, so the token never reaches the browser.
- The iOS app sends the token in a request header rather than the URL, so it isn't stored in the URL cache.
