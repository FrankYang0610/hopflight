import re
from datetime import UTC, datetime
from typing import Any
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from app.schemas.flights import AirportReference, CarrierReference, FlightOffer, FlightSegment, FlightSlice
from app.schemas.places import PlaceSuggestion

_DURATION_RE = re.compile(
    r"^P(?:(?P<days>\d+)D)?(?:T(?:(?P<hours>\d+)H)?(?:(?P<minutes>\d+)M)?(?:(?P<seconds>\d+(?:\.\d+)?)S)?)?$"
)


def parse_duration_minutes(value: str | None) -> int | None:
    """Convert an ISO-8601 duration such as PT2H35M into whole minutes."""
    if not value:
        return None
    match = _DURATION_RE.match(value)
    if not match:
        return None
    parts = match.groupdict()
    seconds = (
        int(parts["days"] or 0) * 86400
        + int(parts["hours"] or 0) * 3600
        + int(parts["minutes"] or 0) * 60
        + float(parts["seconds"] or 0)
    )
    return round(seconds / 60)


def _parse_datetime(value: str | None, timezone_name: str | None) -> datetime:
    if not value:
        raise ValueError("Duffel segment is missing a departure/arrival timestamp")
    parsed = datetime.fromisoformat(value)
    if parsed.tzinfo is None:
        if not timezone_name:
            raise ValueError("Duffel returned a local timestamp without an airport time zone")
        try:
            parsed = parsed.replace(tzinfo=ZoneInfo(timezone_name))
        except ZoneInfoNotFoundError as exc:
            raise ValueError(f"Unknown airport time zone: {timezone_name}") from exc
    return parsed.astimezone(UTC)


def normalize_airport(raw: dict[str, Any] | None) -> AirportReference | None:
    if not raw or not raw.get("iata_code"):
        return None
    return AirportReference(
        id=raw.get("id"),
        iata_code=raw["iata_code"],
        name=raw.get("name"),
        city_name=raw.get("city_name") or (raw.get("city") or {}).get("name"),
        country_code=raw.get("iata_country_code"),
        time_zone=raw.get("time_zone"),
        latitude=raw.get("latitude"),
        longitude=raw.get("longitude"),
    )


def normalize_segment(raw: dict[str, Any]) -> FlightSegment:
    origin = normalize_airport(raw.get("origin"))
    destination = normalize_airport(raw.get("destination"))
    if origin is None or destination is None:
        raise ValueError("Duffel segment is missing a valid origin or destination airport")

    operating = raw.get("operating_carrier") or {}
    marketing = raw.get("marketing_carrier") or {}
    return FlightSegment(
        id=raw.get("id"),
        origin=origin,
        destination=destination,
        departure_time=_parse_datetime(raw.get("departing_at"), origin.time_zone),
        arrival_time=_parse_datetime(raw.get("arriving_at"), destination.time_zone),
        duration=raw.get("duration"),
        duration_minutes=parse_duration_minutes(raw.get("duration")),
        operating_carrier=CarrierReference.model_validate(operating) if operating else None,
        marketing_carrier=CarrierReference.model_validate(marketing) if marketing else None,
        operating_flight_number=(
            f"{operating.get('iata_code', '')}{raw.get('operating_carrier_flight_number', '')}".strip() or None
        ),
        marketing_flight_number=(
            f"{marketing.get('iata_code', '')}{raw.get('marketing_carrier_flight_number', '')}".strip() or None
        ),
        origin_terminal=raw.get("origin_terminal"),
        destination_terminal=raw.get("destination_terminal"),
    )


def normalize_offer(raw: dict[str, Any]) -> FlightOffer:
    slices: list[FlightSlice] = []
    for slice_raw in raw.get("slices") or []:
        segments = [normalize_segment(item) for item in (slice_raw.get("segments") or [])]
        slices.append(
            FlightSlice(
                id=slice_raw.get("id"),
                origin=normalize_airport(slice_raw.get("origin")),
                destination=normalize_airport(slice_raw.get("destination")),
                duration=slice_raw.get("duration"),
                duration_minutes=parse_duration_minutes(slice_raw.get("duration")),
                segments=segments,
            )
        )

    owner = raw.get("owner") or {}
    expires_at = raw.get("expires_at")

    return FlightOffer(
        id=raw.get("id"),
        total_amount=raw.get("total_amount"),
        total_currency=raw.get("total_currency"),
        expires_at=_parse_datetime(expires_at, "UTC") if expires_at else None,
        owner_name=owner.get("name"),
        live_mode=raw.get("live_mode"),
        slices=slices,
    )


def normalize_place(raw: dict[str, Any]) -> PlaceSuggestion | None:
    code = raw.get("iata_code")
    place_type = raw.get("type")
    if not code or place_type not in {"airport", "city"}:
        return None
    nested_city = raw.get("city") or {}
    airports = []
    for airport_raw in raw.get("airports") or []:
        airport = normalize_airport(airport_raw)
        if airport:
            airports.append(airport)
    return PlaceSuggestion(
        id=raw.get("id") or code,
        type=place_type,
        name=raw.get("name") or raw.get("city_name") or code,
        iata_code=code,
        iata_country_code=raw.get("iata_country_code"),
        city_name=raw.get("city_name") or nested_city.get("name"),
        time_zone=raw.get("time_zone"),
        latitude=raw.get("latitude"),
        longitude=raw.get("longitude"),
        airports=airports,
    )
