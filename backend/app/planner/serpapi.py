"""Search Google Flights for complete one-way itineraries via SerpApi."""

from datetime import date
from itertools import pairwise

import httpx

from app.planner.models import Flight, Itinerary, PlannerQuery

ENDPOINT = "https://serpapi.com/search.json"
CABIN_CODES = {"economy": 1, "premium_economy": 2, "business": 3, "first": 4}


class SearchError(Exception):
    def __init__(self, status: int, message: str):
        super().__init__(message)
        self.status = status


def read_itinerary(raw: dict) -> Itinerary:
    flights = [
        Flight(
            origin=leg["departure_airport"]["id"],
            destination=leg["arrival_airport"]["id"],
            origin_name=leg["departure_airport"].get("name"),
            destination_name=leg["arrival_airport"].get("name"),
            departure_local=leg["departure_airport"]["time"],
            arrival_local=leg["arrival_airport"]["time"],
            airline=leg.get("airline", ""),
            operating_airline=leg.get("plane_and_crew_by"),
            number=leg.get("flight_number", ""),
        )
        for leg in raw["flights"]
    ]
    if not flights:
        raise ValueError("Missing flight segments")
    layovers = [None] * (len(flights) - 1)
    stops = raw.get("layovers") or []
    if len(stops) == len(layovers):
        for index, (arrival, departure) in enumerate(pairwise(flights)):
            stop = stops[index]
            if stop.get("id") in (arrival.destination, departure.origin):
                layovers[index] = stop.get("duration")
    return Itinerary(
        flights=flights, layover_minutes=layovers, elapsed_minutes=raw["total_duration"], total=raw.get("price")
    )


def read_results(data: dict) -> list[Itinerary]:
    if data.get("search_metadata", {}).get("status") != "Success":
        raise SearchError(502, "SerpApi could not complete this flight search.")
    rows = (data.get("best_flights") or []) + (data.get("other_flights") or [])
    if not rows and data.get("error"):
        message = data["error"].lower()
        no_results = ("no results", "no flights", "hasn't returned any", "did not return any")
        if not any(phrase in message for phrase in no_results):
            raise SearchError(502, "SerpApi could not complete this flight search.")

    itineraries = []
    for row in rows:
        try:
            itineraries.append(read_itinerary(row))
        except (AttributeError, KeyError, TypeError, ValueError):
            continue
    if rows and not itineraries:
        raise SearchError(502, "SerpApi returned no complete flight itineraries.")
    return itineraries


class GoogleFlights:
    def __init__(self, client: httpx.AsyncClient, key: str):
        self.client = client
        self.key = key

    async def search(
        self, origins: list[str], destinations: list[str], day: date, query: PlannerQuery, max_stops: int
    ) -> list[Itinerary]:
        if not self.key:
            raise SearchError(503, "Set SERPAPI_API_KEY on the backend to search flights.")
        params = {
            "engine": "google_flights",
            "api_key": self.key,
            "type": 2,
            "departure_id": ",".join(origins),
            "arrival_id": ",".join(destinations),
            "outbound_date": day.isoformat(),
            "adults": query.adults,
            "travel_class": CABIN_CODES[query.cabin_class],
            "currency": "HKD",
            "gl": "hk",
            "hl": "en",
            "deep_search": "true",
        }
        if max_stops <= 2:
            params["stops"] = max_stops + 1
        try:
            response = await self.client.get(ENDPOINT, params=params, timeout=90)
        except httpx.RequestError:
            raise SearchError(503, "Google Flights search is temporarily unavailable.") from None
        if response.status_code in (401, 403):
            raise SearchError(503, "SerpApi rejected the backend API key.")
        if response.status_code == 429:
            raise SearchError(429, "SerpApi search limit reached. Check the account quota.")
        if not response.is_success:
            raise SearchError(502, "SerpApi could not complete this flight search.")
        try:
            itineraries = read_results(response.json())
        except (AttributeError, KeyError, TypeError, ValueError):
            raise SearchError(502, "SerpApi returned an incomplete flight response.") from None
        return [
            item
            for item in itineraries
            if len(item.flights) - 1 <= max_stops
            and item.flights[0].origin in origins
            and item.flights[-1].destination in destinations
            and item.flights[0].departure_local.date() == day
        ]
