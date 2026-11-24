from datetime import date

import pytest
from app.main import app
from app.schemas.flights import FlightSearchRequest
from app.services.duffel_client import DuffelClient
from app.services.flight_service import FlightService
from fastapi.testclient import TestClient


class FakeDuffelClient:
    async def create_offer_request(self, **kwargs):
        assert kwargs["origin"] == "HKG"
        assert kwargs["destination"] == "DUT"
        assert kwargs["max_connections"] == 2
        return {
            "data": {
                "id": "orq_mock",
                "offers": [
                    {
                        "id": "off_mock",
                        "total_amount": "200.00",
                        "total_currency": "USD",
                        "slices": [
                            {
                                "segments": [
                                    {
                                        "id": "seg_mock",
                                        "origin": {"iata_code": "HKG", "time_zone": "Asia/Hong_Kong"},
                                        "destination": {"iata_code": "DUT", "time_zone": "America/Anchorage"},
                                        "departing_at": "2026-12-15T10:00:00",
                                        "arriving_at": "2026-12-15T08:00:00",
                                        "duration": "PT10H",
                                    }
                                ]
                            }
                        ],
                    }
                ],
            }
        }


@pytest.mark.asyncio
async def test_flight_service_maps_duffel_response_to_shared_schema():
    service = FlightService(FakeDuffelClient())
    request = FlightSearchRequest(origin="hkg", destination="dut", departure_date=date(2026, 12, 15), max_connections=2)

    response = await service.search(request)

    assert response.offer_request_id == "orq_mock"
    assert response.offer_count == 1
    assert response.offers[0].total_amount == 200
    segment = response.offers[0].slices[0].segments[0]
    assert segment.origin.iata_code == "HKG"
    assert segment.destination.iata_code == "DUT"
    assert segment.duration_minutes == 600


def test_flight_search_request_normalizes_iata_codes():
    request = FlightSearchRequest(origin="hkg", destination="dut", departure_date=date(2026, 12, 15))
    assert request.origin == "HKG"
    assert request.destination == "DUT"


def test_flight_search_request_rejects_same_origin_and_destination():
    with pytest.raises(ValueError):
        FlightSearchRequest(origin="HKG", destination="hkg", departure_date=date(2026, 12, 15))


@pytest.mark.parametrize("field", ["total_amount", "total_currency", "id"])
def test_incomplete_duffel_offer_returns_provider_error(monkeypatch, field):
    async def incomplete_response(self, **kwargs):
        offer = {"id": "off_test", "total_amount": "25.00", "total_currency": "HKD"}
        del offer[field]
        return {"data": {"id": "orq_test", "offers": [offer]}}

    monkeypatch.setattr(DuffelClient, "create_offer_request", incomplete_response)
    with TestClient(app) as client:
        response = client.post(
            "/api/v1/flights/search", json={"origin": "HKG", "destination": "DUT", "departure_date": "2026-12-15"}
        )
    assert response.status_code == 502
    assert field in response.json()["detail"]
