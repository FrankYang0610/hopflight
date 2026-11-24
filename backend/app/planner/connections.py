"""Try one separate-ticket connection when the whole-journey search comes up empty."""

from datetime import UTC, datetime, timedelta
from zoneinfo import ZoneInfo

from app.planner.models import Itinerary, PlannerQuery
from app.planner.network import Network
from app.planner.serpapi import GoogleFlights

MIN_TRANSFER = timedelta(minutes=90)
MAX_TRANSFER = timedelta(hours=18)


def instant(local: datetime, zone: ZoneInfo) -> datetime | None:
    # A local clock without an offset cannot identify a flight during a DST overlap.
    before, after = (local.replace(tzinfo=zone, fold=fold) for fold in (0, 1))
    return before.astimezone(UTC) if before.utcoffset() == after.utcoffset() else None


async def separate_tickets(
    provider: GoogleFlights, net: Network, query: PlannerQuery, origins: list[str], destinations: list[str]
) -> list[Itinerary]:
    gateway = net.gateway(origins, destinations)
    if not gateway or not net.airports[gateway].time_zone:
        return []
    zone = ZoneInfo(net.airports[gateway].time_zone)
    inbound = await provider.search(origins, [gateway], query.departure_date, query, query.max_connections - 1)
    by_day = {}
    for ticket in inbound:
        arrival = instant(ticket.flights[-1].arrival_local, zone)
        if arrival is None or ticket.total is None:
            continue
        days = {(arrival + limit).astimezone(zone).date() for limit in (MIN_TRANSFER, MAX_TRANSFER)}
        for day in days:
            by_day.setdefault(day, []).append((arrival, ticket))

    matches = []
    for day in sorted(by_day)[:2]:
        outbound = await provider.search([gateway], destinations, day, query, query.max_connections - 1)
        for onward in outbound:
            departure = instant(onward.flights[0].departure_local, zone)
            if departure is None or onward.total is None:
                continue
            onward_airports = onward.airport_codes() - {gateway}
            for arrival, first in by_day[day]:
                wait = departure - arrival
                if not MIN_TRANSFER <= wait <= MAX_TRANSFER:
                    continue
                flights = first.flights + onward.flights
                if len(flights) - 1 > query.max_connections:
                    continue
                if onward_airports.intersection(first.airport_codes()):
                    continue
                minutes = int(wait.total_seconds() // 60)
                matches.append(
                    Itinerary(
                        flights=flights,
                        separate_at=len(first.flights),
                        layover_minutes=[*first.layover_minutes, minutes, *onward.layover_minutes],
                        elapsed_minutes=first.elapsed_minutes + minutes + onward.elapsed_minutes,
                        total=first.total + onward.total,
                    )
                )
    return matches
