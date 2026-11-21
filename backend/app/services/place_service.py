from app.schemas.places import PlaceSuggestionsResponse
from app.services.duffel_client import DuffelClient
from app.services.normalizer import normalize_place


class PlaceService:
    def __init__(self, client: DuffelClient) -> None:
        self.client = client

    async def suggest(self, query: str) -> PlaceSuggestionsResponse:
        raw = await self.client.suggest_places(query)
        places = [
            normalized
            for item in (raw.get("data") or [])
            if (normalized := normalize_place(item)) is not None
        ]
        return PlaceSuggestionsResponse(places=places)
