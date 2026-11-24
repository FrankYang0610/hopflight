from contextlib import contextmanager
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Query, Request

from app.schemas.flights import AirportListResponse, FlightSearchRequest, FlightSearchResponse
from app.schemas.places import PlaceSuggestionsResponse
from app.services.duffel_client import DuffelError
from app.services.flight_service import FlightService

router = APIRouter()


def get_flight_service(request: Request) -> FlightService:
    return request.app.state.flight_service


DuffelService = Annotated[FlightService, Depends(get_flight_service)]


@contextmanager
def handle_duffel_errors():
    try:
        yield
    except DuffelError as error:
        status = {429: 503, 503: 503, 504: 504}.get(error.status_code, 502)
        raise HTTPException(
            status, detail={"message": str(error), "provider": "duffel", "request_id": error.request_id}
        ) from error
    except ValueError as error:
        raise HTTPException(502, detail=f"Could not normalize Duffel response: {error}") from error


@router.post("/flights/search", response_model=FlightSearchResponse, tags=["Flights"])
async def search_flights(request: FlightSearchRequest, service: DuffelService) -> FlightSearchResponse:
    """Search Duffel for offers between two places on a departure date."""
    with handle_duffel_errors():
        return await service.search(request)


@router.get("/places/suggestions", response_model=PlaceSuggestionsResponse, tags=["Places"])
async def suggest_places(
    service: DuffelService, query: str = Query(min_length=2, max_length=100, description="Airport, city, or IATA code")
) -> PlaceSuggestionsResponse:
    """Search Duffel's place-suggestion endpoint for airports and cities."""
    with handle_duffel_errors():
        return await service.suggest_places(query.strip())


@router.get("/airports", response_model=AirportListResponse, tags=["Places"])
async def list_airports(
    service: DuffelService,
    limit: int = Query(default=50, ge=1, le=200),
    country_code: str | None = Query(default=None, min_length=2, max_length=2),
    after: str | None = Query(default=None, description="Duffel pagination cursor"),
) -> AirportListResponse:
    """List a page of airports, optionally filtered by ISO country code."""
    if country_code:
        country_code = country_code.upper()
    with handle_duffel_errors():
        return await service.list_airports(limit=limit, country_code=country_code, after=after)
