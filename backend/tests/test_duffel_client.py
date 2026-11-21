import json

import httpx
import pytest

from app.services.duffel_client import DuffelClient, DuffelNotConfiguredError


@pytest.mark.asyncio
async def test_create_offer_request_sends_expected_duffel_v2_request():
    captured = {}

    def handler(request: httpx.Request) -> httpx.Response:
        captured["method"] = request.method
        captured["url"] = str(request.url)
        captured["headers"] = request.headers
        captured["json"] = json.loads(request.content)
        return httpx.Response(200, json={"data": {"id": "orq_mock", "offers": []}})

    http = httpx.AsyncClient(
        base_url="https://api.duffel.com",
        transport=httpx.MockTransport(handler),
    )
    client = DuffelClient(token="duffel_test_fake", http_client=http)
    try:
        response = await client.create_offer_request(
            origin="HKG",
            destination="DUT",
            departure_date="2026-12-15",
            passengers=[{"type": "adult"}],
            cabin_class="economy",
            max_connections=2,
            supplier_timeout_ms=15000,
        )
    finally:
        await http.aclose()

    assert response["data"]["id"] == "orq_mock"
    assert captured["method"] == "POST"
    assert "/air/offer_requests" in captured["url"]
    assert "max_connections=2" in captured["url"]
    assert captured["headers"]["authorization"] == "Bearer duffel_test_fake"
    assert captured["headers"]["duffel-version"] == "v2"
    assert captured["json"]["data"]["slices"][0] == {
        "origin": "HKG",
        "destination": "DUT",
        "departure_date": "2026-12-15",
    }


@pytest.mark.asyncio
async def test_client_fails_clearly_when_token_is_not_configured():
    http = httpx.AsyncClient(base_url="https://api.duffel.com")
    client = DuffelClient(token=None, http_client=http)
    try:
        with pytest.raises(DuffelNotConfiguredError):
            await client.suggest_places("Heathrow")
    finally:
        await http.aclose()
