from datetime import date
from typing import Any

from app.schemas.flights import (
    AirportListResponse,
    AirportReference,
    FlightOffer,
    FlightSearchRequest,
    FlightSearchResponse,
)
from app.services.duffel_client import DuffelClient
from app.services.normalizer import normalize_offer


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
        offers_raw = data.get("offers") or []
        offers = [normalize_offer(offer) for offer in offers_raw]
        return FlightSearchResponse(
            offer_request_id=data.get("id") or "unknown-request",
            origin=request.origin,
            destination=request.destination,
            departure_date=request.departure_date,
            offers=offers,
            offer_count=len(offers),
        )

    async def list_airports(
        self,
        *,
        limit: int,
        country_code: str | None,
        after: str | None,
    ) -> AirportListResponse:
        raw = await self.client.list_airports(
            limit=limit, country_code=country_code, after=after
        )
        airports = []
        for item in raw.get("data") or []:
            code = item.get("iata_code")
            if not code:
                continue
            airports.append(
                AirportReference(
                    id=item.get("id"),
                    iata_code=code,
                    name=item.get("name"),
                    city_name=item.get("city_name"),
                    country_code=item.get("iata_country_code"),
                    time_zone=item.get("time_zone"),
                    latitude=item.get("latitude"),
                    longitude=item.get("longitude"),
                )
            )
        meta: dict[str, Any] = raw.get("meta") or {}
        return AirportListResponse(
            airports=airports,
            limit=limit,
            next_cursor=meta.get("after"),
        )
