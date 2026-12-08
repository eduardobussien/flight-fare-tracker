# Next steps

Where the project stood when it was wrapped up (December 2026), and what to pick up next.

---

## Where you left off

- **Last feature commit:** `30bede7` *iOS: show prices in dollars, euros, or both* (2026-11-01), on `main`.
- **iOS app:** complete for personal use. Live Travelpayouts round trips from Las Vegas, St. George and Cedar City to the Americas; filters (airport, oneworld, trip length, leave/return weekdays, presets); dollars/euros; real on-device price history with a chart; unit tests for filters, money, normalization and history.
- **Web app:** Phases 0 and 2 done **on mock data**: SQLite schema, mock provider, dashboard (cheapest now, per-route fares with oneworld badges, fare calendar, trend chart), CI on GitHub Actions. Phase 1 (real data) was paused after the provider switched from Sky Scrapper to Travelpayouts.
- **Branches:** only `main` is active. `ios/data-model` was merged in PR #1 and can be deleted on GitHub whenever you like.
- **Two-computer split:** the web app was worked on from a Windows laptop, the iOS app on a Mac. Before starting on a new machine, check that the Windows laptop has nothing unpushed (`git status` there should say "up to date with origin/main" and show no changes).

---

## Setting up again

Follow **"Setting up on a new computer"** in the [README](../README.md). You will need to recreate two git-ignored files from their templates, using your Travelpayouts token (keep it in a password manager):

| File | Copy from | Used by |
|---|---|---|
| `.env.local` | `.env.example` | Web app |
| `ios/FlightFareTracker/FlightFareTracker/Secrets.swift` | `ios/Secrets.example.swift` | iOS app (won't build without it) |

Things that are **not** in git and won't come back on their own:

- **The web SQLite database (`data/`)**: mock data only; rebuild with `npm run db:seed && npm run fetch:mock && npm run backfill:mock`.
- **iOS price history**: lives inside each simulator/iPhone. A new Mac starts with empty history (the chart says "Collecting price history" until two days are saved).
- **Xcode signing**: simulator builds need nothing. For a real iPhone, sign in with your Apple ID in Xcode and pick your team; Xcode recreates the certificate.
- **The original "project bible" design doc**: code comments refer to it ("bible §4" etc.), but it isn't in the repo.

---

## Unfinished work

### Web app

1. **Phase 1: real fares from Travelpayouts.** Replace the mock in `lib/flightProvider.ts` (`searchFaresLive`) with a Travelpayouts client, reading `TRAVELPAYOUTS_TOKEN` from `.env.local` on the server only. `ios/.../TravelpayoutsService.swift` is a working reference for the endpoint (`/aviasales/v3/prices_for_dates`), the `X-Access-Token` header and the response shape.
2. **Rethink the web routes.** `lib/seedData.ts` tracks Cedar City-area airports to the Canary Islands (LPA, TFN). The iOS work showed the free cached data has **no fares** for those routes. Mirror the iOS approach (cheapest round trips from LAS/SGU/CDC to the Americas) or pick popular routes.
3. **Remove the Sky Scrapper leftovers:** `lib/skyscanner.ts`, `scripts/resolveAirports.ts`, the `RAPIDAPI_*` parts of `lib/config.ts`, the `resolve:airports` npm script, and the `sky_id`/`entity_id` airport columns (plus `ensureAirportColumns` in `lib/db.ts`).
4. **Phase 3: oneworld toggle** across the dashboard (badges already exist).
5. **Phase 4: scheduled fetch** so history builds up on its own (e.g. a GitHub Actions cron or a hosted job), respecting the free-tier quota (`FLIGHT_MAX_CALLS_PER_RUN`).

### iOS app

6. **History only grows on days the app is opened.** A background refresh (`BGAppRefreshTask`) could save a snapshot daily without opening the app.
7. **Nice-to-haves:** price-drop alerts (local notifications), a saved "watch list" of destinations, a home-screen widget showing the cheapest trip.

---

## Known bugs and rough edges

- **Stale comments** that describe an older design (behaviour is fine, the text is wrong):
  - `TravelpayoutsService.swift` header says "one-way deals"; the code keeps round trips only.
  - `lib/flightProvider.ts` says the real provider will be "Skyscanner via RapidAPI"; the plan is Travelpayouts.
  - `app/page.tsx` header says the trend chart "is layered in next"; it already exists.
- **Currency mismatch (web):** mock fares are in USD while `lib/config.ts` defaults to EUR. Pick one when Phase 1 lands.
- **oneworld member list may be out of date** (both `lib/oneworld.ts` and `Oneworld.swift`): Oman Air (`WY`) became a member in 2025 and is missing, and Hawaiian Airlines' status is worth checking. Verify against oneworld.com and keep the two lists in sync.
- **The iOS token is compiled into the app.** That's fine for your own builds, but anyone who has a copy of the built app could extract the token. Don't distribute the app (TestFlight/App Store) with your personal token; a real release would call the API through a small server of your own.
- **Cached prices can be stale** (by design of the free API). The app shows the "seen on" date and a Check price link; budget-airline fares exclude bags and seats.
- **Codeshares aren't visible:** the API returns one airline per fare, so a oneworld flight sold under another code may not be flagged.

---

## Good next tasks (small, in a sensible order)

1. Fix the three stale comments above (a gentle warm-up: read the file, change words, run tests).
2. Add Oman Air to both oneworld lists, with a unit test in each app.
3. Delete the merged `ios/data-model` branch on GitHub.
4. Web: write `lib/travelpayouts.ts` that fetches and normalizes deals for one origin, with a unit test using saved JSON (copy the iOS `NormalizeTests` idea).
5. Web: wire it into `searchFaresLive`, switch `.env.local` to `FLIGHT_PROVIDER_MODE=live`, and update `seedData.ts` routes.
6. Web: remove the Sky Scrapper code (task 3 above).
7. iOS: add a background refresh so history builds daily.
