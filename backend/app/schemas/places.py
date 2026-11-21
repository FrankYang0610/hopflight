from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

from app.schemas.flights import AirportReference


class PlaceSuggestion(BaseModel):
    model_config = ConfigDict(extra="ignore")

    id: str
    type: Literal["airport", "city"]
    name: str
    iata_code: str
    iata_country_code: str | None = None
    city_name: str | None = None
    time_zone: str | None = None
    latitude: float | None = None
    longitude: float | None = None
    airports: list[AirportReference] = Field(default_factory=list)


class PlaceSuggestionsResponse(BaseModel):
    places: list[PlaceSuggestion]
