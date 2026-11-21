import re
from datetime import datetime, timezone
from decimal import Decimal, InvalidOperation
from typing import Any
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from app.schemas.flights import (
    AirportReference,
    CarrierReference,
    FlightOffer,
    FlightSegment,
    FlightSlice,
)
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
    normalized = value.replace("Z", "+00:00")
    parsed = datetime.fromisoformat(normalized)
    if parsed.tzinfo is None:
        if not timezone_name:
            raise ValueError("Duffel returned a local timestamp without an airport time zone")
        try:
            parsed = parsed.replace(tzinfo=ZoneInfo(timezone_name))
        except ZoneInfoNotFoundError as exc:
            raise ValueError(f"Unknown airport time zone: {timezone_name}") from exc
    return parsed.astimezone(timezone.utc)


def _airport(raw: dict[str, Any] | None) -> AirportReference | None:
    if not raw:
        return None
    code = raw.get("iata_code")
    if not code:
        return None
    return AirportReference(
        id=raw.get("id"),
        iata_code=code,
        name=raw.get("name"),
        city_name=raw.get("city_name") or (raw.get("city") or {}).get("name"),
        country_code=raw.get("iata_country_code"),
        time_zone=raw.get("time_zone"),
        latitude=raw.get("latitude"),
        longitude=raw.get("longitude"),
    )


def normalize_segment(raw: dict[str, Any]) -> FlightSegment:
    origin_raw = raw.get("origin") or {}
    destination_raw = raw.get("destination") or {}
    origin = _airport(origin_raw)
    destination = _airport(destination_raw)
    if origin is None or destination is None:
        raise ValueError("Duffel segment is missing a valid origin or destination airport")

    operating = raw.get("operating_carrier") or {}
    marketing = raw.get("marketing_carrier") or {}
    return FlightSegment(
        id=raw.get("id") or "unknown-segment",
        origin=origin,
        destination=destination,
        departure_time=_parse_datetime(raw.get("departing_at"), origin.time_zone),
        arrival_time=_parse_datetime(raw.get("arriving_at"), destination.time_zone),
        duration=raw.get("duration"),
        duration_minutes=parse_duration_minutes(raw.get("duration")),
        operating_carrier=CarrierReference(
            name=operating.get("name"), iata_code=operating.get("iata_code")
        ) if operating else None,
        marketing_carrier=CarrierReference(
            name=marketing.get("name"), iata_code=marketing.get("iata_code")
        ) if marketing else None,
        operating_flight_number=(
            f"{operating.get('iata_code', '')}{raw.get('operating_carrier_flight_number', '')}".strip()
            or None
        ),
        marketing_flight_number=(
            f"{marketing.get('iata_code', '')}{raw.get('marketing_carrier_flight_number', '')}".strip()
            or None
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
                origin=_airport(slice_raw.get("origin")),
                destination=_airport(slice_raw.get("destination")),
                duration=slice_raw.get("duration"),
                duration_minutes=parse_duration_minutes(slice_raw.get("duration")),
                segments=segments,
            )
        )

    try:
        amount = Decimal(str(raw.get("total_amount", "0")))
    except InvalidOperation as exc:
        raise ValueError("Duffel offer contains an invalid total_amount") from exc

    owner = raw.get("owner") or {}
    expires_at = raw.get("expires_at")
    parsed_expiry = None
    if expires_at:
        parsed_expiry = _parse_datetime(expires_at, "UTC")

    return FlightOffer(
        id=raw.get("id") or "unknown-offer",
        total_amount=amount,
        total_currency=raw.get("total_currency") or "XXX",
        expires_at=parsed_expiry,
        owner_name=owner.get("name"),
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
        airport = _airport(airport_raw)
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
