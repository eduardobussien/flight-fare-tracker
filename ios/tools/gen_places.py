#!/usr/bin/env python3
"""Regenerate ios/FlightFareTracker/FlightFareTracker/Places.json.

Downloads Travelpayouts' public airports/cities data (no token needed) and
writes every flightable airport and city code in the Americas as
code -> [country code, city name]. The app uses it to (1) keep only US /
Americas destinations and (2) show city names. Run from anywhere:

    python3 ios/tools/gen_places.py
"""
import json
import os
import urllib.request

# The Americas: North, Central, South America + Caribbean, incl. US territories.
AMERICAS = set("""
US CA MX GT BZ SV HN NI CR PA
CU JM HT DO PR BS BB TT AG DM GD KN LC VC AW CW BQ SX MF BL KY TC VG VI AI MS GP MQ BM PM GL
CO VE GY SR GF EC PE BO BR PY UY AR CL FK
GU AS MP UM
""".split())

OUT = os.path.join(os.path.dirname(__file__), "..", "FlightFareTracker", "FlightFareTracker", "Places.json")


def fetch(name):
    url = f"https://api.travelpayouts.com/data/en/{name}.json"
    with urllib.request.urlopen(url, timeout=60) as resp:
        return json.load(resp)


def english_name(item):
    return (item.get("name_translations") or {}).get("en") or item.get("name")


def main():
    airports = fetch("airports")
    cities = {c["code"]: c for c in fetch("cities")}

    places = {}
    # City/metro codes (NYC, CHI, ...) first, then airports (LAX, JFK, ...).
    for code, city in cities.items():
        if city.get("country_code") in AMERICAS and city.get("has_flightable_airport"):
            places[code] = [city["country_code"], english_name(city)]
    for airport in airports:
        if airport.get("country_code") not in AMERICAS or not airport.get("flightable"):
            continue
        city = cities.get(airport.get("city_code"))
        name = english_name(city) if city else english_name(airport)
        places[airport["code"]] = [airport["country_code"], name]

    places = {code: value for code, value in places.items() if value[1]}
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump(places, fh, separators=(",", ":"), sort_keys=True, ensure_ascii=False)
    print(f"wrote {len(places)} places to {os.path.normpath(OUT)}")


if __name__ == "__main__":
    main()
