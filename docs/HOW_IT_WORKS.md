# How Flight Fare Tracker works

A beginner-friendly tour of this repo: what it does, what it's built with, where everything lives, how data moves, and what to learn next. No prior knowledge assumed. Each new term is explained the first time it appears.

---

## 1. What the app does

Flight Fare Tracker finds **cheap round-trip flights** and **remembers prices over time**, so you can see whether a fare is going up or down. It pays special attention to **oneworld** airlines (American, Iberia, British Airways, Alaska…), because flying them earns Iberia points.

There are **two separate apps in one repo** (a "monorepo"):

| | iOS app (`ios/`) | Web app (repo root) |
|---|---|---|
| Runs on | iPhone / iPhone Simulator | Your browser, served by your own computer |
| Data | **Real prices** from the Travelpayouts API | **Real prices** (live mode) or **fake "mock" prices** |
| Saves history in | SwiftData (a database on the phone) | SQLite (a database file in `data/`) |
| Status | Working and polished | Dashboard works; real data not wired yet |

The iOS app is the more finished one. The web app was built first, then paused while the iOS app got real data.

---

## 2. The tech stack (and what each piece is for)

### iOS app

- **Swift**: Apple's programming language.
- **SwiftUI**: Apple's way of building screens. You *describe* what the screen should look like for the current data ("a list of these routes"), and SwiftUI redraws it whenever the data changes.
- **SwiftData**: Apple's on-device database. Used to save one snapshot of prices per day, building price history.
- **Swift Charts**: draws the price-history chart.
- **URLSession**: Apple's built-in tool for making web requests (calling the flight API).
- **Swift Testing**: the unit-test framework (`@Test`, `#expect`).
- **Xcode**: the Mac app you build and run everything in.

### Web app

- **TypeScript**: JavaScript with *types*. You declare "this is a number" or "this is a Fare", and mistakes get caught before the code runs.
- **Node.js**: runs JavaScript/TypeScript outside the browser (on your computer or a server).
- **Next.js 16**: a framework for building websites with React. It handles pages, routing (which URL shows which page), and running code on the server.
- **React**: the library that builds the user interface out of reusable *components*.
- **SQLite + better-sqlite3**: SQLite is a whole database stored in a single file. `better-sqlite3` is the Node library that reads and writes it.
- **Tailwind CSS**: styling through short class names like `text-sm font-bold` instead of separate CSS files.
- **Recharts**: draws the price-trend chart in the browser.
- **ESLint**: spots common code mistakes ("linting").
- **tsx / node:test**: run TypeScript scripts and unit tests directly.
- **GitHub Actions** (`.github/workflows/ci.yml`): every push to GitHub automatically runs typecheck, lint, tests and a build. This is "CI" (Continuous Integration), the green/red badge in the README.

### Shared outside services

- **Travelpayouts Flight Data API** (Aviasales): free, no credit card. Returns *recently cached* prices, not live quotes. Needs a **token** (a secret password for the API).
- **frankfurter.dev**: free daily USD→EUR exchange rate (no key). Used by the iOS app.

---

## 3. Where everything lives

```
flight-fare-tracker/
├── README.md               Overview + setup steps (start here)
├── docs/                   This guide and NEXT_STEPS.md
├── .env.example            Template for web-app settings (placeholders only)
├── .env.local              YOUR real settings + token. Git-ignored, never committed
├── .gitignore              Tells git which files to never track (secrets, builds, DB)
├── .nvmrc                  "Use Node 22" for nvm
├── package.json            Web app: dependencies + the `npm run …` commands
├── package-lock.json       Exact versions of every dependency (for repeatable installs)
├── .github/workflows/ci.yml  The automatic checks GitHub runs on every push
│
├── app/                    WEB: pages and API endpoints (Next.js "App Router")
│   ├── page.tsx            The dashboard at http://localhost:3000
│   ├── layout.tsx          The HTML shell around every page (title, fonts)
│   ├── globals.css         Global styles (Tailwind)
│   ├── components/PriceTrendSparkline.tsx  The trend chart (runs in the browser)
│   └── api/health/route.ts http://localhost:3000/api/health → JSON summary of the DB
│
├── lib/                    WEB: the "engine room". All logic, no UI
│   ├── types.ts            The shapes of data: Route, Fare, Airport, PricePoint
│   ├── schema.ts           The database tables (SQL)
│   ├── db.ts               Opens the SQLite file, creates tables, converts rows ↔ objects
│   ├── repository.ts       Every database query lives here (insert fares, get cheapest…)
│   ├── flightProvider.ts   THE door to flight data: mock or real (FLIGHT_PROVIDER_MODE)
│   ├── travelpayouts.ts    Talks to the Travelpayouts API and cleans up its answer
│   ├── fetchJob.ts         The fetch loop: one route at a time, keeps going on errors
│   ├── oneworld.ts         The list of oneworld airlines + "is this fare oneworld?"
│   ├── seedData.ts         Your airport list (from .env.local) + example defaults
│   ├── config.ts           Settings read from .env.local (mostly for the old API attempt)
│   └── skyscanner.ts       Old Sky Scrapper API client. Unused, to be removed
│
├── scripts/                WEB: one-off commands you run with `npm run …`
│   ├── seed.ts             Fill the DB with routes + airports  (npm run db:seed)
│   ├── fetchFares.ts       Get one round of fares (mock or real) (npm run fetch)
│   ├── backfillMock.ts     Add 14 days of fake history          (npm run backfill:mock)
│   └── resolveAirports.ts  For the old API. Unused
│
├── tests/                  WEB: unit tests (npm test)
├── data/                   WEB: the SQLite database file. Git-ignored, rebuilt by scripts
│
└── ios/                    iOS APP
    ├── Secrets.example.swift   Template for the token file (placeholder only)
    ├── tools/gen_places.py     Regenerates Places.json from public airport data
    └── FlightFareTracker/
        ├── FlightFareTracker.xcodeproj   Open this in Xcode
        ├── FlightFareTracker/            The app's source code
        │   ├── FlightFareTrackerApp.swift  Starting point: creates the DB + the store
        │   ├── Secrets.swift               YOUR token. Git-ignored, never committed
        │   ├── TravelpayoutsService.swift  ALL network calls + cleaning up API data
        │   ├── FaresStore.swift            The app's "brain": holds data, loads, saves history
        │   ├── Models.swift                Route, Fare, FareFilter, trip presets, PricePoint
        │   ├── FareSnapshot.swift          One saved fare in the on-device database
        │   ├── HomeAirport.swift           Vegas / St. George / Cedar City (names, colors)
        │   ├── Airports.swift + Places.json  City names + "is this in the Americas?"
        │   ├── Money.swift                 Dollars/euros display + exchange rate
        │   ├── Oneworld.swift              oneworld airline list
        │   ├── ContentView.swift           Main screen (list, filters, cheapest card)
        │   ├── RouteDetailView.swift       One destination: all fares + history chart
        │   ├── OneworldBadge.swift         The little "oneworld" pill
        │   └── MockData.swift              Fake data for Xcode previews only
        └── FlightFareTrackerTests/         Unit tests (⌘U in Xcode)
```

---

## 4. How data flows

### iOS app (real data)

```
 You open the app / pull to refresh
            │
            ▼
 ContentView  ──asks──▶  FaresStore.load()
                              │  (runs 3 requests at once: LAS, SGU, CDC
                              │   + 1 exchange-rate request)
                              ▼
                   TravelpayoutsService.cheapestDeals()
                              │  HTTPS GET api.travelpayouts.com/aviasales/v3/prices_for_dates
                              │  token sent in the "X-Access-Token" header
                              ▼
                   Raw JSON  ──normalize──▶  [Route] + [Fare]
                              │  • keeps round trips only
                              │  • keeps destinations in the Americas (Places.json)
                              │  • keeps cheapest fare per destination + airline
                              │  • flags oneworld airlines (Oneworld.swift)
                              ▼
                   FaresStore updates `routes` and `fares`
                      ├──▶ SwiftUI notices the change and redraws the screens
                      └──▶ recordSnapshot(): saves today's fares as FareSnapshot rows
                                 (one set per day, older than 180 days deleted)
                                        │
 RouteDetailView  ◀── priceHistory() reads snapshots back → chart
```

Key idea: **the screens never talk to the internet or database directly.** They only read from `FaresStore`, and `FaresStore` is the only thing that talks to `TravelpayoutsService` and SwiftData. That separation makes the code testable and easy to change.

### Web app

```
 npm run db:seed        ──▶  seedData.ts ──▶ repository ──▶ SQLite (routes, airports)
 npm run fetch          ──▶  fetchJob ──▶ flightProvider.searchFares()
                                   │   mock: made-up prices
                                   │   live: travelpayouts.ts ──▶ api.travelpayouts.com
                                   │
                                   ▼
                             repository.insertFares() ──▶ SQLite (fares table)

 Browser visits /  ──▶  app/page.tsx (runs on the SERVER)
                           │  reads SQLite via repository.ts
                           │  (cheapest now, latest fares, price history)
                           ▼
                        HTML sent to the browser
                           └─▶ PriceTrendSparkline (runs in the BROWSER) draws the chart
```

Key idea: **the database is the cache.** Loading the page never calls a flight API; it only reads what's already stored. A separate fetch job writes new prices in. When the real API is added, only `flightProvider.ts` changes.

---

## 5. Key concepts, explained simply

**API**: a website made for programs instead of people. You send a request to a URL, and it answers with data (usually JSON) instead of a web page.

**JSON**: a text format for data: `{"price": 129, "airline": "AA"}`. Nearly every API speaks it.

**API token / key**: a password that identifies you to an API. Anyone who has it can use your account's quota, so it lives only in git-ignored files (`.env.local`, `Secrets.swift`) and never in code that gets committed.

**Environment variables (`.env.local`)**: settings handed to the program from outside the code, so the same code can run with different settings (mock vs live, different tokens) without edits. `.env.example` shows *which* settings exist; `.env.local` holds *your* values.

**Normalization**: turning messy, provider-specific API data into the app's own clean shapes (`Route`, `Fare`). Everything after that point doesn't care which API the data came from.

**Mock data**: fake but realistic data, so you can build and test screens without a network, a token or quota limits.

**Database, table, row**: a database is organized storage; a table is like a spreadsheet (e.g. `fares`); each row is one record (one fare). **SQL** is the language for asking it questions (`SELECT … WHERE route_id = 3`).

**Repository pattern**: putting every database query in one file (`repository.ts`) so the rest of the app calls friendly functions like `getCheapestFareForRoute()` instead of writing SQL everywhere.

**Server vs client (web)**: in Next.js, *Server Components* (like `page.tsx`) run on your computer/server and can read the database and secrets. *Client Components* (marked `"use client"`, like the chart) run in the visitor's browser and must never touch secrets.

**State and observation (iOS)**: `FaresStore` is marked `@Observable`. When its data changes, any SwiftUI view that uses that data redraws automatically. You change the data, not the screen.

**async / await**: a way to write code that waits for slow things (network requests) without freezing the app. `await service.cheapestDeals(...)` means "pause here until the answer arrives, but let the UI keep working."

**Unit tests**: small programs that check one piece of logic ("does the weekend filter accept a Friday→Sunday trip?"). They run in seconds, need no network, and catch it when a later change breaks something.

**git, commit, branch, push**: git records snapshots of your files (*commits*). A *branch* is a separate line of work. *Pushing* uploads your commits to GitHub; *pulling* downloads others'. `.gitignore` lists files git should never record.

**CI (Continuous Integration)**: GitHub re-runs your checks on every push, on a clean machine, so "works on my laptop" problems show up early.

**Cached prices**: Travelpayouts doesn't search airlines live. It reports prices other people recently found. They can be stale, which is why each fare shows the day it was seen and a **Check price** button.

---

## 6. What to study next

Roughly in order. Each step makes this codebase easier to read.

1. **git basics**: commit, branch, pull, push, `.gitignore`. Try: the free [Pro Git book](https://git-scm.com/book), chapters 1–3.
2. **Swift language**: optionals (`String?`), structs vs classes, enums, closures. Apple's *The Swift Programming Language* "A Swift Tour".
3. **SwiftUI**: Apple's free [SwiftUI Tutorials](https://developer.apple.com/tutorials/swiftui) and *Develop in Swift*. Then reread `ContentView.swift`.
4. **Swift concurrency**: `async/await`, `Task`, task groups. Then reread `FaresStore.load()`.
5. **SwiftData**: `@Model`, `ModelContext`, `#Predicate`. Then reread `FareSnapshot.swift` and `recordSnapshot()`.
6. **HTTP and JSON**: what a GET request, headers and status codes are; `Codable` in Swift. Then reread `TravelpayoutsService.swift`.
7. **JavaScript → TypeScript**: [javascript.info](https://javascript.info), then the [TypeScript Handbook](https://www.typescriptlang.org/docs/handbook/intro.html).
8. **React and Next.js**: the official [react.dev](https://react.dev/learn) tutorial, then [Next.js Learn](https://nextjs.org/learn) (App Router, Server vs Client Components).
9. **SQL**: SELECT, WHERE, JOIN, GROUP BY ([SQLBolt](https://sqlbolt.com) is interactive). Then reread `lib/repository.ts`.
10. **Testing**: write one new test in each app (e.g. a new `FareFilter` case) and watch it pass and fail.

A good habit: pick one file, read it top to bottom, then change one small thing and run the tests.
