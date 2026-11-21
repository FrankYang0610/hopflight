# Multi-Stop Flight Finder — Flight Data API

A small FastAPI service for the **flight-data/API-integration part** of the course project. It searches Duffel, normalizes returned offers and flight segments, and exposes airport/place lookup endpoints.

> **Important scope note:** Duffel's flight-search API returns bookable offers for a requested origin/destination/date. An offer can already contain multiple segments. This is not a global, downloadable, real-time database of every scheduled flight between every airport. Your teammate's route engine can use the returned segments as inputs, but discovering arbitrary global multi-stop routes may require repeated searches over a selected set of candidate hubs or a separate public timetable dataset. Plan API usage and rate limits accordingly.

## 1. Requirements

- Python 3.11 or newer
- A Duffel account and a **test-mode** access token
- Git (recommended)

Duffel API token is read only from the backend environment. Never put it in the Android app or commit it to Git.

## 2. Setup

```bash
# From the flight_backend directory
python -m venv .venv

# macOS/Linux
source .venv/bin/activate

# Windows PowerShell
# .venv\Scripts\Activate.ps1

pip install -r requirements.txt
cp .env.example .env
```

Edit `.env` and set `DUFFEL_API_TOKEN` to your test token. Leave it unset to run the app and explore its health endpoint; provider-backed endpoints will return HTTP 503 until configured.

## 3. Run the API

```bash
uvicorn app.main:app --reload
```

- Health: http://127.0.0.1:8000/health
- Interactive Swagger docs: http://127.0.0.1:8000/docs
- OpenAPI schema: http://127.0.0.1:8000/openapi.json

## 4. Endpoints

### `POST /api/v1/flights/search`

Example request:

```json
{
  "origin": "HKG",
  "destination": "UNK",
  "departure_date": "2026-12-15",
  "passengers": [{ "type": "adult" }],
  "cabin_class": "economy",
  "max_connections": 2,
  "supplier_timeout_ms": 20000
}
```

- `origin` and `destination` can be airport or city IATA codes supported by Duffel.
- Passengers must provide exactly one of `type` or `age`. For travellers under 18, provide their age.
- `max_connections=0` asks Duffel for direct flights only; `1` permits one connection, etc.
- The API returns **offers**, each containing slices and one or more segments.
- All normalized segment timestamps are timezone-aware UTC datetimes. Duffel's local timestamps are interpreted using the origin/destination airport time zone.

### `GET /api/v1/places/suggestions?query=heathrow`

Returns city/airport suggestions for an autocomplete field.

### `GET /api/v1/airports?country_code=US&limit=100`

Returns one page of airports. If `next_cursor` is non-null, pass it as `after` to fetch the next page.

## 5. Important data-model rule for Person 2

A `FlightSegment` represents one physical flight leg, but **does not contain a price**. `FlightOffer.total_amount` is the total price for the entire offer (which may contain multiple segments). Do not copy that offer total onto every segment or sum it repeatedly. If the graph algorithm needs standalone leg prices, those must come from separate one-way/direct offers or another pricing source.

The shared models are in `app/schemas/flights.py`. Please agree with your teammate before renaming fields; both modules should import the same Pydantic classes.

## 6. Project structure

```text
app/
├── main.py                    # FastAPI app and lifecycle
├── api/
│   ├── dependencies.py        # Shared service dependencies
│   └── routes.py              # HTTP endpoints
├── core/
│   └── config.py              # Environment configuration
├── schemas/
│   ├── flights.py             # Shared flight request/response models
│   └── places.py              # Place suggestion models
└── services/
    ├── duffel_client.py       # HTTPX wrapper for Duffel v2
    ├── flight_service.py      # Search and airport application logic
    ├── place_service.py      # Place suggestion logic
    └── normalizer.py          # Duffel response -> project schema
```

## 7. Tests

```bash
pytest -q
```

The included tests cover duration parsing, time-zone normalization, offer pricing semantics, and place normalization. They do not make live Duffel requests.

## 8. Before submitting the project

- Add tests around mocked Duffel HTTP responses and API error handling.
- Review Duffel's current access, usage limits, and test-mode availability.
- Consider caching airport/place lookups to avoid unnecessary provider calls.
- Keep the token in `.env` locally and in environment variables when deployed.
- Check the current Duffel documentation before relying on an endpoint or response field: https://duffel.com/docs/api/v2/offer-requests
