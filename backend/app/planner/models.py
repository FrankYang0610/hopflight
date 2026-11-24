from datetime import date, datetime

from pydantic import BaseModel, Field

from app.schemas.flights import AirportReference, CabinClass


class PlannerQuery(BaseModel):
    origin: str = Field(min_length=2, max_length=100)
    destination: str = Field(min_length=2, max_length=100)
    departure_date: date
    max_connections: int = Field(default=4, ge=0, le=6)
    adults: int = Field(default=1, ge=1, le=9)
    cabin_class: CabinClass = "economy"


class Flight(BaseModel):
    origin: str
    destination: str
    origin_name: str | None = None
    destination_name: str | None = None
    departure_local: datetime
    arrival_local: datetime
    airline: str
    operating_airline: str | None = None
    number: str


class Itinerary(BaseModel):
    flights: list[Flight]
    layover_minutes: list[int | None]
    elapsed_minutes: int
    total: int | None
    currency: str = "HKD"
    # The second ticket starts at this flight index for a locally assembled itinerary.
    separate_at: int | None = None

    def airport_codes(self) -> set[str]:
        return {code for leg in self.flights for code in (leg.origin, leg.destination)}


class SearchResult(BaseModel):
    itineraries: list[Itinerary]
    places: dict[str, AirportReference]

    @classmethod
    def from_itineraries(cls, items: list[Itinerary], airports: dict[str, AirportReference]):
        ranked = sorted(
            items, key=lambda item: (item.total if item.total is not None else float("inf"), item.elapsed_minutes)
        )
        itineraries = []
        seen = set()
        codes = set()
        for item in ranked:
            # Best flights and other flights can quote different fares for the same legs.
            key = tuple((f.origin, f.destination, f.number, f.departure_local, f.arrival_local) for f in item.flights)
            if key not in seen:
                seen.add(key)
                itineraries.append(item)
                codes.update(item.airport_codes())
        return cls(itineraries=itineraries, places={c: airports.get(c) or AirportReference(iata_code=c) for c in codes})
