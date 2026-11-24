from app.schemas.flights import AirportListResponse, FlightSearchRequest, FlightSearchResponse
from app.schemas.places import PlaceSuggestionsResponse
from app.services.duffel_client import DuffelClient
from app.services.normalizer import normalize_airport, normalize_offer, normalize_place


class FlightService:
    def __init__(self, client: DuffelClient) -> None:
        self.client = client

    async def search(self, request: FlightSearchRequest) -> FlightSearchResponse:
        passengers = [passenger.model_dump(exclude_none=True) for passenger in request.passengers]
        raw = await self.client.create_offer_request(
            origin=request.origin,
            destination=request.destination,
            departure_date=request.departure_date.isoformat(),
            passengers=passengers,
            cabin_class=request.cabin_class,
            max_connections=request.max_connections,
            supplier_timeout_ms=request.supplier_timeout_ms,
        )
        data = raw.get("data") or {}
        offers = [normalize_offer(offer) for offer in data.get("offers") or []]
        return FlightSearchResponse(
            live_mode=data.get("live_mode"),
            offer_request_id=data.get("id"),
            origin=request.origin,
            destination=request.destination,
            departure_date=request.departure_date,
            offers=offers,
            offer_count=len(offers),
        )

    async def list_airports(self, *, limit: int, country_code: str | None, after: str | None) -> AirportListResponse:
        raw = await self.client.list_airports(limit=limit, country_code=country_code, after=after)
        airports = [airport for item in raw.get("data") or [] if (airport := normalize_airport(item)) is not None]
        return AirportListResponse(airports=airports, limit=limit, next_cursor=(raw.get("meta") or {}).get("after"))

    async def suggest_places(self, query: str) -> PlaceSuggestionsResponse:
        raw = await self.client.suggest_places(query)
        places = [place for item in raw.get("data") or [] if (place := normalize_place(item)) is not None]
        return PlaceSuggestionsResponse(places=places)
