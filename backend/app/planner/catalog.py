"""Retrieve the current airport and route index used to select fare API queries."""

import asyncio
from time import monotonic

import httpx

from app.planner.network import Network

CATALOG_URL = "https://api.github.com/repos/Jonty/airline-route-data/contents/airline_routes.json"
LOOKUP_TTL = 15 * 60


class CatalogUnavailable(Exception):
    pass


class RouteCatalog:
    def __init__(self, client: httpx.AsyncClient):
        self.client = client
        self.lock = asyncio.Lock()
        self.current: Network | None = None
        self.etag: str | None = None
        self.checked = 0.0

    async def get(self) -> Network:
        async with self.lock:
            if self.current is not None and monotonic() - self.checked < LOOKUP_TTL:
                return self.current
            headers = {"Accept": "application/vnd.github.raw+json"}
            if self.etag:
                headers["If-None-Match"] = self.etag
            try:
                response = await self.client.get(CATALOG_URL, headers=headers, follow_redirects=True)
                if response.status_code != 304 or self.current is None:
                    response.raise_for_status()
                    self.current = await asyncio.to_thread(self._decode, response)
                    self.etag = response.headers.get("ETag")
            except (httpx.HTTPError, KeyError, AttributeError, TypeError, ValueError) as error:
                raise CatalogUnavailable(
                    "The airport and route data provider is unavailable. Try again shortly."
                ) from error
            self.checked = monotonic()
            return self.current

    @staticmethod
    def _decode(response: httpx.Response) -> Network:
        data = response.json()
        if not isinstance(data, dict) or not data:
            raise ValueError("Empty airport catalogue")
        return Network(data)
