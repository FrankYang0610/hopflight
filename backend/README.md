# HopFlight API

The FastAPI service searches Google Flights via SerpApi for one-way itineraries. A separate adapter exposes Duffel offers and place lookups.

## Running locally

Set `SERPAPI_API_KEY` in `backend/.env` or the environment. Run from the repository root with uv and Python 3.11 or newer.

```sh
uv venv --python 3.11 backend/.venv
uv pip install --python backend/.venv/bin/python -r backend/requirements.txt
backend/.venv/bin/python backend/run.py
```

The API listens on port 8000. Open the [interactive API reference](http://127.0.0.1:8000/docs) to try the endpoints. Use `--port` to select another port.

## Planner endpoints

| Method | Endpoint | Purpose |
| --- | --- | --- |
| GET | `/api/v1/planner/places?query=Unalaska` | Find airport codes by city, airport name or IATA code |
| GET | `/api/v1/planner/airports?country_code=ZA&limit=25` | Browse airports, following `next_cursor` with `after` |
| POST | `/api/v1/planner/routes` | Search one-way itineraries and return flight segments, layovers and HKD quotes |
| GET | `/health` | Check service availability and provider configuration |

Example route search

```json
{
  "origin": "Hong Kong",
  "destination": "Ushuaia",
  "departure_date": "2026-12-15",
  "max_connections": 4,
  "adults": 1,
  "cabin_class": "economy"
}
```

Choose a departure date that is today or later at the origin for a live search. The planner accepts up to six connections. Exact city names expand to airports in that city. For ambiguous cities in multiple countries select a specific airport.

## Flight search

The [SerpApi Google Flights API](https://serpapi.com/google-flights-api) receives one whole-trip request for the selected date, cabin and party. We combine its best and other results, keep the cheapest quote for identical flights, and apply the selected stop limit. Each flight retains its local departure and arrival dates and times. The map follows the reported flights, including itineraries with an airport change.

If the whole-trip search succeeds but returns no eligible itinerary, the planner can try separate tickets through one gateway serving the destination. It looks up the inbound ticket and checks up to two local departure dates for the onward ticket. The flights must meet at the same airport with 90 minutes to 18 hours between tickets and satisfy the overall stop limit. This costs at most three extra searches. Provider errors and nonstop-only queries do not trigger separate-ticket searches.

The [airport directory](https://github.com/Jonty/airline-route-data) supplies city lookups, coordinates, time zones and possible gateways. The backend caches it for 15 minutes and revalidates it using its ETag. Flight dates, times and fares come from SerpApi.

## Optional Duffel adapter

Set `DUFFEL_API_TOKEN` in the server process or in an ignored `backend/.env` file to enable the original endpoints. `backend/.env.example` documents the settings.

| Method | Endpoint | Purpose |
| --- | --- | --- |
| POST | `/api/v1/flights/search` | Normalize Duffel offers, slices and flight segments |
| GET | `/api/v1/places/suggestions?query=heathrow` | Request Duffel place suggestions |
| GET | `/api/v1/airports?country_code=US&limit=100` | Browse the Duffel airport catalogue |

A Duffel fare applies to its complete offer. Segments retain individual departure and arrival times. The response preserves the test/live mode. See the [Duffel offer request reference](https://duffel.com/docs/api/v2/offer-requests) and [split-ticket guide](https://duffel.com/docs/guides/selling-split-ticket-itineraries).

## Tests

From the repository root:

```sh
backend/.venv/bin/python -m pytest -q backend/tests
```

The tests use mocked supplier responses for flight searches, airport data and Duffel offers.
