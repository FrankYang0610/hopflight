"""Resolve airport names and select a gateway for separate-ticket searches."""

import json
import unicodedata
from collections import defaultdict
from pathlib import Path

from app.schemas.flights import AirportReference


def fold(text: str) -> str:
    return "".join(c for c in unicodedata.normalize("NFKD", text.casefold()) if not unicodedata.combining(c))


class Network:
    @classmethod
    def from_bundled_data(cls) -> "Network":
        path = Path(__file__).parent / "data" / "airline_routes.json"
        with path.open("rb") as source:
            return cls(json.load(source))

    def __init__(self, records: dict):
        self.airports = {}
        self.edges = {}
        self.inbound = defaultdict(list)
        self.cities = defaultdict(list)
        self.names = defaultdict(list)
        self.search_index = {}
        for code, record in records.items():
            airport = AirportReference(
                iata_code=code,
                name=record["name"],
                city_name=record["city_name"],
                country_code=record["country_code"],
                time_zone=record["timezone"],
                latitude=record["latitude"],
                longitude=record["longitude"],
            )
            self.airports[code] = airport
            self.cities[fold(airport.city_name or airport.name or code)].append(code)
            if airport.name:
                self.names[fold(airport.name)].append(code)
            self.search_index[code] = fold(
                " ".join(filter(None, [code, airport.city_name, airport.name, record["country"]]))
            )
            destinations = {r["iata"] for r in record["routes"] if r["iata"] in records}
            self.edges[code] = destinations
            for target in destinations:
                self.inbound[target].append(code)

        # An airport can receive a new IATA code while keeping its physical ICAO identifier.
        active_by_icao = defaultdict(list)
        for code, record in records.items():
            if record.get("icao") and (self.edges[code] or self.inbound[code]):
                active_by_icao[(record["country_code"], record["icao"])].append(code)
        self.aliases = {}
        for code, record in records.items():
            if not self.edges[code] and not self.inbound[code]:
                active = active_by_icao.get((record["country_code"], record.get("icao")), [])
                if len(active) == 1:
                    self.aliases[code] = active[0]

    def suggestions(self, query: str, limit: int = 12) -> list[AirportReference]:
        term = fold(query.strip())
        matches = [code for code, text in self.search_index.items() if term in text]
        matches.sort(
            key=lambda code: (
                code != term.upper(),
                fold(self.airports[code].city_name or "") != term,
                -len(self.edges[code]),
                code,
            )
        )
        canonical = dict.fromkeys(self.aliases.get(code, code) for code in matches)
        return [self.airports[code] for code in list(canonical)[:limit]]

    def resolve(self, query: str) -> list[str]:
        code = query.strip().upper()
        if code in self.airports:
            return [self.aliases.get(code, code)]
        term = fold(query.strip())
        matches = self.cities.get(term) or self.names.get(term, [])
        if len({self.airports[c].country_code for c in matches}) > 1:
            raise ValueError(f"Multiple cities match {query}. Select an airport.")
        if not matches:
            raise ValueError(f"Unknown airport or city: {query}. Choose a suggested airport.")
        return list(dict.fromkeys(self.aliases.get(code, code) for code in matches))

    def gateway(self, origins: list[str], destinations: list[str]) -> str | None:
        """Prefer a direct connection from an origin, then the best-connected gateway."""
        options = {c for d in destinations for c in self.inbound[d]} - set(origins + destinations)
        return min(
            options, key=lambda c: (not any(c in self.edges[o] for o in origins), -len(self.edges[c]), c), default=None
        )
