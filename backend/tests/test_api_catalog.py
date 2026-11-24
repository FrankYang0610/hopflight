import httpx
import pytest
from app.planner.catalog import CatalogUnavailable, RouteCatalog


async def test_expired_catalog_revalidates_and_picks_up_changes(sample_records, monkeypatch):
    requests = []

    def upstream(request):
        requests.append(request)
        if len(requests) == 1:
            return httpx.Response(200, json=sample_records, headers={"ETag": '"v1"'})
        assert request.headers["If-None-Match"] == '"v1"'
        if len(requests) == 2:
            return httpx.Response(304)
        changed = {**sample_records, "DUT": {**sample_records["DUT"], "city_name": "Updated city"}}
        return httpx.Response(200, json=changed, headers={"ETag": '"v2"'})

    async with httpx.AsyncClient(transport=httpx.MockTransport(upstream)) as client:
        catalog = RouteCatalog(client)
        first = await catalog.get()
        assert await catalog.get() is first
        assert len(requests) == 1
        monkeypatch.setattr("app.planner.catalog.LOOKUP_TTL", 0)
        assert await catalog.get() is first
        current = await catalog.get()
        assert current.resolve("Updated city") == ["DUT"]
        assert len(requests) == 3


@pytest.mark.parametrize("bad_response", [httpx.Response(503), httpx.Response(200, json={})])
async def test_failed_revalidation_cannot_serve_a_previous_index(sample_records, bad_response, monkeypatch):
    responses = iter([httpx.Response(200, json=sample_records), bad_response])
    async with httpx.AsyncClient(transport=httpx.MockTransport(lambda _: next(responses))) as client:
        catalog = RouteCatalog(client)
        await catalog.get()
        monkeypatch.setattr("app.planner.catalog.LOOKUP_TTL", 0)
        with pytest.raises(CatalogUnavailable):
            await catalog.get()
