from typing import Any

import httpx


class DuffelError(Exception):
    """A safe, provider-related error that can be translated into an HTTP response."""

    def __init__(self, message: str, status_code: int = 502, request_id: str | None = None):
        super().__init__(message)
        self.message = message
        self.status_code = status_code
        self.request_id = request_id


class DuffelNotConfiguredError(DuffelError):
    def __init__(self) -> None:
        super().__init__("Duffel API token is not configured. Set DUFFEL_API_TOKEN.", 503)


class DuffelClient:
    """Small async HTTP client for the Duffel v2 REST API."""

    def __init__(
        self,
        token: str | None,
        base_url: str = "https://api.duffel.com",
        version: str = "v2",
        timeout_seconds: float = 45.0,
        http_client: httpx.AsyncClient | None = None,
    ) -> None:
        self.token = token
        self.base_url = base_url.rstrip("/")
        self.version = version
        self._owns_client = http_client is None
        self.http = http_client or httpx.AsyncClient(
            base_url=self.base_url,
            timeout=httpx.Timeout(timeout_seconds),
            headers={
                "Accept": "application/json",
                "Content-Type": "application/json",
                "Accept-Encoding": "gzip",
            },
        )

    async def aclose(self) -> None:
        if self._owns_client:
            await self.http.aclose()

    async def create_offer_request(
        self,
        *,
        origin: str,
        destination: str,
        departure_date: str,
        passengers: list[dict[str, Any]],
        cabin_class: str,
        max_connections: int,
        supplier_timeout_ms: int,
    ) -> dict[str, Any]:
        payload = {
            "data": {
                "slices": [
                    {
                        "origin": origin,
                        "destination": destination,
                        "departure_date": departure_date,
                    }
                ],
                "passengers": passengers,
                "cabin_class": cabin_class,
            }
        }
        params = {
            "return_offers": "true",
            "max_connections": max_connections,
            "supplier_timeout": supplier_timeout_ms,
        }
        return await self._request("POST", "/air/offer_requests", params=params, json=payload)

    async def suggest_places(self, query: str) -> dict[str, Any]:
        return await self._request("GET", "/places/suggestions", params={"query": query})

    async def list_airports(
        self,
        *,
        limit: int = 50,
        country_code: str | None = None,
        after: str | None = None,
    ) -> dict[str, Any]:
        params: dict[str, Any] = {"limit": limit}
        if country_code:
            params["iata_country_code"] = country_code
        if after:
            params["after"] = after
        return await self._request("GET", "/air/airports", params=params)

    async def _request(self, method: str, path: str, **kwargs: Any) -> dict[str, Any]:
        if not self.token:
            raise DuffelNotConfiguredError()

        headers = {
            "Authorization": f"Bearer {self.token}",
            "Duffel-Version": self.version,
        }
        try:
            response = await self.http.request(method, path, headers=headers, **kwargs)
        except httpx.TimeoutException as exc:
            raise DuffelError("Duffel request timed out. Try again.", 504) from exc
        except httpx.RequestError as exc:
            raise DuffelError("Could not connect to Duffel.", 502) from exc

        request_id = response.headers.get("x-request-id")
        if response.is_error:
            # Avoid returning raw provider payloads, which may contain unnecessary details.
            try:
                body = response.json()
                provider_message = body.get("errors", [{}])[0].get("message")
            except (ValueError, AttributeError, IndexError, TypeError):
                provider_message = None
            message = provider_message or f"Duffel returned HTTP {response.status_code}."
            raise DuffelError(message, response.status_code, request_id)

        try:
            return response.json()
        except ValueError as exc:
            raise DuffelError("Duffel returned an invalid JSON response.", 502, request_id) from exc
