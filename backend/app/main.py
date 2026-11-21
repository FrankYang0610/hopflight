from contextlib import asynccontextmanager

from fastapi import FastAPI

from app.api.routes import router
from app.core.config import get_settings
from app.services.duffel_client import DuffelClient

settings = get_settings()


@asynccontextmanager
async def lifespan(app: FastAPI):
    app.state.duffel_client = DuffelClient(
        token=settings.duffel_api_token,
        base_url=settings.duffel_base_url,
        version=settings.duffel_version,
        timeout_seconds=settings.duffel_timeout_seconds,
    )
    yield
    await app.state.duffel_client.aclose()


app = FastAPI(
    title=settings.app_name,
    description=(
        "Flight-data service for the Multi-Stop Flight Finder course project. "
        "This API searches Duffel offers and normalizes their airport and segment data."
    ),
    version="0.1.0",
    lifespan=lifespan,
)
app.include_router(router, prefix=settings.api_v1_prefix)


@app.get("/health", tags=["Health"])
async def health() -> dict[str, str | bool]:
    return {
        "status": "ok",
        "provider": "duffel",
        "provider_configured": bool(settings.duffel_api_token),
    }
