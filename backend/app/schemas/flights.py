from datetime import date, datetime
from decimal import Decimal
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

CabinClass = Literal["economy", "premium_economy", "business", "first"]
PassengerType = Literal["adult", "child", "infant_without_seat", "infant_with_seat"]


class PassengerInput(BaseModel):
    """Duffel accepts either a passenger type or an age for each passenger."""

    type: PassengerType | None = None
    age: int | None = Field(default=None, ge=0, le=17)

    @model_validator(mode="after")
    def validate_exactly_one_descriptor(self) -> "PassengerInput":
        if (self.type is None) == (self.age is None):
            raise ValueError("Provide exactly one of 'type' or 'age' for each passenger")
        return self


class FlightSearchRequest(BaseModel):
    origin: str = Field(min_length=3, max_length=3, examples=["HKG"])
    destination: str = Field(min_length=3, max_length=3, examples=["UNK"])
    departure_date: date
    passengers: list[PassengerInput] = Field(
        default_factory=lambda: [PassengerInput(type="adult")], min_length=1, max_length=9
    )
    cabin_class: CabinClass = "economy"
    max_connections: int = Field(default=1, ge=0, le=4)
    supplier_timeout_ms: int = Field(default=20000, ge=2000, le=60000)

    @field_validator("origin", "destination")
    @classmethod
    def normalize_iata_code(cls, value: str) -> str:
        value = value.strip().upper()
        if not value.isalpha():
            raise ValueError("Airport/city code must contain three letters")
        return value

    @model_validator(mode="after")
    def origin_and_destination_must_differ(self) -> "FlightSearchRequest":
        if self.origin == self.destination:
            raise ValueError("Origin and destination must be different")
        return self


class AirportReference(BaseModel):
    model_config = ConfigDict(extra="ignore")

    id: str | None = None
    iata_code: str
    name: str | None = None
    city_name: str | None = None
    country_code: str | None = None
    time_zone: str | None = None
    latitude: float | None = None
    longitude: float | None = None


class CarrierReference(BaseModel):
    model_config = ConfigDict(extra="ignore")

    name: str | None = None
    iata_code: str | None = None


class FlightSegment(BaseModel):
    """One aircraft leg. It deliberately has no segment-level fare."""

    model_config = ConfigDict(extra="ignore")

    id: str
    origin: AirportReference
    destination: AirportReference
    departure_time: datetime
    arrival_time: datetime
    duration: str | None = None
    duration_minutes: int | None = None
    operating_carrier: CarrierReference | None = None
    marketing_carrier: CarrierReference | None = None
    operating_flight_number: str | None = None
    marketing_flight_number: str | None = None
    origin_terminal: str | None = None
    destination_terminal: str | None = None


class FlightSlice(BaseModel):
    """A requested journey leg, which may contain one or more flight segments."""

    model_config = ConfigDict(extra="ignore")

    id: str | None = None
    origin: AirportReference | None = None
    destination: AirportReference | None = None
    duration: str | None = None
    duration_minutes: int | None = None
    segments: list[FlightSegment] = Field(default_factory=list)


class FlightOffer(BaseModel):
    """A priceable offer; its total price applies to the entire offer."""

    model_config = ConfigDict(extra="ignore")

    id: str
    total_amount: Decimal
    total_currency: str
    expires_at: datetime | None = None
    owner_name: str | None = None
    slices: list[FlightSlice] = Field(default_factory=list)

    @property
    def segment_count(self) -> int:
        return sum(len(item.segments) for item in self.slices)

    @property
    def connection_count(self) -> int:
        return sum(max(0, len(item.segments) - 1) for item in self.slices)


class FlightSearchResponse(BaseModel):
    provider: Literal["duffel"] = "duffel"
    offer_request_id: str
    origin: str
    destination: str
    departure_date: date
    offers: list[FlightOffer] = Field(default_factory=list)
    offer_count: int
    note: str = (
        "Prices belong to complete offers, not individual segments. Do not divide or "
        "duplicate an offer's total price across its segments."
    )


class AirportListResponse(BaseModel):
    airports: list[AirportReference]
    limit: int
    next_cursor: str | None = None
