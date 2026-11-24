from datetime import datetime
from zoneinfo import ZoneInfo

from fastapi import APIRouter, HTTPException, Query, Request

from app.planner.catalog import CatalogUnavailable
from app.planner.connections import separate_tickets
from app.planner.models import PlannerQuery, SearchResult
from app.planner.network import Network
from app.planner.serpapi import SearchError

router = APIRouter(prefix="/planner", tags=["Worldwide planner"])


async def catalog(request: Request) -> Network:
    try:
        return await request.app.state.catalog.get()
    except CatalogUnavailable as error:
        raise HTTPException(503, str(error)) from error


@router.get("/places")
async def places(request: Request, query: str = Query(min_length=2, max_length=100)):
    net = await catalog(request)
    return {
        "places": [
            dict(p.model_dump(), type="airport", iata_country_code=p.country_code) for p in net.suggestions(query)
        ]
    }


@router.post("/routes", response_model=SearchResult)
async def routes(query: PlannerQuery, request: Request):
    net = await catalog(request)
    try:
        origins = net.resolve(query.origin)
        destinations = net.resolve(query.destination)
    except ValueError as error:
        raise HTTPException(422, str(error)) from error
    if set(origins).intersection(destinations):
        raise HTTPException(422, "Choose different origin and destination airports.")
    today = min(datetime.now(ZoneInfo(net.airports[c].time_zone or "Etc/GMT+12")).date() for c in origins)
    if query.departure_date < today:
        raise HTTPException(422, "Choose today or a future departure date at the origin airport.")
    provider = request.app.state.google_flights
    try:
        items = await provider.search(origins, destinations, query.departure_date, query, query.max_connections)
        if not items and query.max_connections:
            items = await separate_tickets(provider, net, query, origins, destinations)
    except SearchError as error:
        raise HTTPException(error.status, str(error)) from error

    return SearchResult.from_itineraries(items, net.airports)


@router.get("/airports")
async def airport_directory(
    request: Request, country_code: str = "", after: str = "", limit: int = Query(25, ge=1, le=200)
):
    airports = (await catalog(request)).airports
    country_code = country_code.upper()
    codes = sorted(
        code
        for code, airport in airports.items()
        if code > after and (not country_code or airport.country_code == country_code)
    )
    return {
        "airports": [airports[c] for c in codes[:limit]],
        "next_cursor": codes[limit - 1] if len(codes) > limit else None,
    }
