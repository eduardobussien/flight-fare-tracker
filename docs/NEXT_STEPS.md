# Next steps

Where the project stood when it was wrapped up (December 2026), and what to pick up next.

---

## Where you left off

- **Last feature commit:** `30bede7` *iOS: show prices in dollars, euros, or both* (2026-11-01), on `main`.
- **iOS app:** complete for personal use. Live Travelpayouts round trips from the airports you choose in "My airports" to the Americas; filters (airport, oneworld, trip length, leave/return weekdays, presets); dollars/euros; real on-device price history with a chart; unit tests for filters, money, normalization, history and the airport list.
- **Web app:** Phases 0–2 done, with **real fares** in live mode: SQLite schema, mock provider, dashboard (cheapest now, per-route fares with oneworld badges, fare calendar, trend chart), CI on GitHub Actions. Next: oneworld toggle (Phase 3) and scheduled fetch (Phase 4).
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

- **The web SQLite databases (`data/`)**: mock data can be rebuilt with `npm run db:seed && npm run fetch && npm run backfill:mock`. Real price history (`flight-fares-live.db`) can't be rebuilt; copy that file to a cloud drive if you want to keep it.
- **iOS price history**: lives inside each simulator/iPhone. A new Mac starts with empty history (the chart says "Collecting price history" until two days are saved).
- **Xcode signing**: simulator builds need nothing. For a real iPhone, sign in with your Apple ID in Xcode and pick your team; Xcode recreates the certificate.
- **The original "project bible" design doc**: code comments refer to it ("bible §4" etc.), but it isn't in the repo.

---

## Unfinished work

### Web app

1. ✅ **Phase 1: real fares from Travelpayouts.** `FLIGHT_PROVIDER_MODE=live` + `npm run fetch`. Real fares get their own database file.
2. ✅ **Web routes are a setting.** `FLIGHT_ORIGINS` / `FLIGHT_DESTINATIONS` in `.env.local` (examples: LAS, JFK, LAX → MIA, ORD, SEA, CUN, LHR). Personal airports go there, never in the code. The iOS app has the same idea as an in-app editor ("My airports").
3. ✅ **Sky Scrapper code removed.** (Older databases keep two unused `sky_id`/`entity_id` columns, which are harmless.)
4. **Phase 3: oneworld toggle** across the dashboard (badges already exist).
5. **Phase 4: scheduled fetch** so history builds up on its own (e.g. a GitHub Actions cron or a hosted job), respecting the free-tier quota (`FLIGHT_MAX_CALLS_PER_RUN`).

### iOS app

6. **History only grows on days the app is opened.** A background refresh (`BGAppRefreshTask`) could save a snapshot daily without opening the app.
7. **Nice-to-haves:** price-drop alerts (local notifications), a saved "watch list" of destinations, a home-screen widget showing the cheapest trip.

---

## Known bugs and rough edges

- **Currency (web):** fares default to USD (`FLIGHT_CURRENCY`). Saved prices aren't converted, so changing currency later mixes USD and EUR in a route's history.
- **Live fares are for any travel date**, cheapest per airline. The "cheapest by date" chips show those dates; there's no way yet to ask for specific dates.
- **Date chips have no year:** live fares can be up to a year out, so "Nov 16" after "Feb 7" means next November. Showing the year when it isn't this year (`fmtDay` in `app/page.tsx`) would fix it.
- **The oneworld list is maintained by hand** in two places (`lib/oneworld.ts` and `Oneworld.swift`, 16 members as of Dec 2026). When the alliance changes, update both and the member-count tests.
- **The iOS token is compiled into the app.** That's fine for your own builds, but anyone who has a copy of the built app could extract the token. Don't distribute the app (TestFlight/App Store) with your personal token; a real release would call the API through a small server of your own.
- **Cached prices can be stale** (by design of the free API). The app shows the "seen on" date and a Check price link; budget-airline fares exclude bags and seats.
- **Codeshares aren't visible:** the API returns one airline per fare, so a oneworld flight sold under another code may not be flagged.

---

## Good next tasks (small, in a sensible order)

Done: stale comments fixed; Oman Air, Hawaiian and Royal Air Maroc added to both oneworld lists, with tests; merged `ios/data-model` branch deleted; `lib/travelpayouts.ts` client written and tested (not wired in yet); web airport list is now a setting with example defaults; the website shows real fares in live mode; the old Sky Scrapper code is removed.

1. Reword the remaining personal parts for a public audience: the README and docs intros ("the owner", Iberia points), and the web's unused `drive_minutes_from_cdc` column (CDC = Cedar City).
2. iOS: add a background refresh so history builds daily.
