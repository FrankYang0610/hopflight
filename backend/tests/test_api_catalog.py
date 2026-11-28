import httpx
from fastapi.testclient import TestClient

from app.main import app


def test_planner_uses_bundled_airports_offline(monkeypatch):
    async def unexpected_request(self, request, **kwargs):
        raise AssertionError(f"Unexpected outbound request to {request.url}")

    monkeypatch.setattr(httpx.AsyncClient, "send", unexpected_request)
    with TestClient(app) as client:
        places = client.get("/api/v1/planner/places", params={"query": "HKG"})
        assert places.status_code == 200
        assert places.json()["places"][0]["iata_code"] == "HKG"
        airports = client.get("/api/v1/planner/airports", params={"country_code": "HK"})
        assert airports.status_code == 200
        assert "HKG" in {airport["iata_code"] for airport in airports.json()["airports"]}
        assert "TPE" in app.state.network.edges["HKG"]
