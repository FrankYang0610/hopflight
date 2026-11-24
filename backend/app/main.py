from contextlib import asynccontextmanager

import httpx
from fastapi import FastAPI

from app.api.planner import router as planner_router
from app.api.routes import router
from app.core.config import Settings
from app.planner.catalog import RouteCatalog
from app.planner.serpapi import GoogleFlights
from app.services.duffel_client import DuffelClient
from app.services.flight_service import FlightService

settings = Settings()


@asynccontextmanager
async def lifespan(app: FastAPI):
    duffel = DuffelClient(
        token=settings.duffel_api_token,
        base_url=settings.duffel_base_url,
        version=settings.duffel_version,
        timeout_seconds=settings.duffel_timeout_seconds,
    )
    app.state.flight_service = FlightService(duffel)
    try:
        async with httpx.AsyncClient(timeout=35) as client:
            app.state.catalog = RouteCatalog(client)
            key = settings.serpapi_api_key
            app.state.google_flights = GoogleFlights(client, key.get_secret_value() if key else "")
            yield
    finally:
        await duffel.aclose()


app = FastAPI(
    title=settings.app_name,
    description=(
        "One-way flight search, fares and connections from Google Flights via SerpApi. "
        "The Duffel adapter also exposes normalized offers and airport data."
    ),
    version="0.1.0",
    lifespan=lifespan,
)
app.include_router(router, prefix=settings.api_v1_prefix)
app.include_router(planner_router, prefix=settings.api_v1_prefix)


@app.get("/health", tags=["Health"])
async def health() -> dict[str, str | bool]:
    return {
        "status": "ok",
        "planner_provider": "SerpApi",
        "planner_configured": bool(settings.serpapi_api_key),
        "provider": "duffel",
        "provider_configured": bool(settings.duffel_api_token),
    }
