from fastapi import Request

from app.services.duffel_client import DuffelClient
from app.services.flight_service import FlightService
from app.services.place_service import PlaceService


def get_duffel_client(request: Request) -> DuffelClient:
    return request.app.state.duffel_client


def get_flight_service(request: Request) -> FlightService:
    return FlightService(get_duffel_client(request))


def get_place_service(request: Request) -> PlaceService:
    return PlaceService(get_duffel_client(request))
