from fastapi import APIRouter, Depends, HTTPException, Query

from app.api.dependencies import get_flight_service, get_place_service
from app.schemas.flights import AirportListResponse, FlightSearchRequest, FlightSearchResponse
from app.schemas.places import PlaceSuggestionsResponse
from app.services.duffel_client import DuffelError
from app.services.flight_service import FlightService
from app.services.place_service import PlaceService

router = APIRouter()


def _provider_http_error(exc: DuffelError) -> HTTPException:
    # A 429 from Duffel means the upstream provider throttled this backend.
    if exc.status_code == 429:
        status = 503
    elif exc.status_code == 504:
        status = 504
    elif exc.status_code == 503:
        status = 503
    else:
        status = 502
    return HTTPException(
        status_code=status,
        detail={"message": exc.message, "provider": "duffel", "request_id": exc.request_id},
    )


@router.post("/flights/search", response_model=FlightSearchResponse, tags=["Flights"])
async def search_flights(
    request: FlightSearchRequest,
    service: FlightService = Depends(get_flight_service),
) -> FlightSearchResponse:
    """Search Duffel for offers between two places on a departure date."""
    try:
        return await service.search(request)
    except DuffelError as exc:
        raise _provider_http_error(exc) from exc
    except ValueError as exc:
        raise HTTPException(status_code=502, detail=f"Could not normalize Duffel response: {exc}") from exc


@router.get("/places/suggestions", response_model=PlaceSuggestionsResponse, tags=["Places"])
async def suggest_places(
    query: str = Query(min_length=2, max_length=100, description="Airport, city, or IATA code"),
    service: PlaceService = Depends(get_place_service),
) -> PlaceSuggestionsResponse:
    """Search Duffel's place-suggestion endpoint for airports and cities."""
    try:
        return await service.suggest(query.strip())
    except DuffelError as exc:
        raise _provider_http_error(exc) from exc
    except ValueError as exc:
        raise HTTPException(status_code=502, detail=f"Could not normalize Duffel response: {exc}") from exc


@router.get("/airports", response_model=AirportListResponse, tags=["Places"])
async def list_airports(
    limit: int = Query(default=50, ge=1, le=200),
    country_code: str | None = Query(default=None, min_length=2, max_length=2),
    after: str | None = Query(default=None, description="Duffel pagination cursor"),
    service: FlightService = Depends(get_flight_service),
) -> AirportListResponse:
    """List a page of airports, optionally filtered by ISO country code."""
    if country_code:
        country_code = country_code.upper()
    try:
        return await service.list_airports(
            limit=limit, country_code=country_code, after=after
        )
    except DuffelError as exc:
        raise _provider_http_error(exc) from exc
