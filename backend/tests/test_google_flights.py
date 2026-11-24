from datetime import date, timedelta

import httpx
import pytest
from app.main import app
from app.planner.catalog import RouteCatalog
from app.planner.serpapi import GoogleFlights
from fastapi.testclient import TestClient

DAY = date.today() + timedelta(days=10)


def leg(origin, destination, departure, arrival, day=DAY, arrival_day=None):
    return {
        "departure_airport": {"id": origin, "time": f"{day} {departure}"},
        "arrival_airport": {"id": destination, "time": f"{arrival_day or day} {arrival}"},
        "flight_number": "QA 7",
    }


def offer(flights, price, duration, layovers=()):
    return {"flights": flights, "price": price, "total_duration": duration, "layovers": layovers}


@pytest.fixture
def search(monkeypatch, sample_network):
    async def catalog(self):
        return sample_network

    monkeypatch.setattr(RouteCatalog, "get", catalog)

    def run(handler, **fields):
        calls = []

        def send(request):
            params = dict(request.url.params)
            calls.append(params)
            return handler(params)

        with TestClient(app) as client:

            async def install():
                upstream = httpx.AsyncClient(transport=httpx.MockTransport(send))
                app.state.google_flights = GoogleFlights(upstream, "test-key")
                return upstream

            upstream = client.portal.call(install)
            try:
                response = client.post(
                    "/api/v1/planner/routes",
                    json={
                        "origin": "Hong Kong",
                        "destination": "Unalaska",
                        "departure_date": DAY.isoformat(),
                        **fields,
                    },
                )
            finally:
                client.portal.call(upstream.aclose)
        return response, calls

    return run


def success(**fields):
    return httpx.Response(200, json={"search_metadata": {"status": "Success"}, **fields})


def test_complete_trip_uses_one_search_and_preserves_segments(search):
    f = offer(
        [leg("HKG", "SEA", "10:00", "08:00"), leg("SEA", "DUT", "10:15", "13:00")],
        1600,
        750,
        [{"id": "SEA", "duration": 135}],
    )
    outbound, onward = f["flights"]
    outbound["departure_airport"]["name"] = "Hong Kong International Airport"
    outbound["arrival_airport"]["name"] = "Seattle-Tacoma International Airport"
    outbound.update(airline="Alaska", plane_and_crew_by="Horizon Air")
    onward["airline"] = "Alaska"
    same_flights = {**f, "price": 1800}
    response, calls = search(
        lambda _: success(best_flights=[same_flights], other_flights=[f]),
        adults=2,
        cabin_class="premium_economy",
        max_connections=1,
    )
    assert response.status_code == 200
    assert len(calls) == 1
    assert (
        calls[0].items()
        >= {
            "type": "2",
            "currency": "HKD",
            "departure_id": "HKG",
            "arrival_id": "DUT",
            "adults": "2",
            "travel_class": "2",
            "stops": "2",
        }.items()
    )
    result = response.json()
    assert set(result["places"]) == {"HKG", "SEA", "DUT"}
    (item,) = result["itineraries"]
    assert item["total"] == 1600 and item["separate_at"] is None
    assert item["layover_minutes"] == [135]
    assert item["flights"][0]["arrival_local"].endswith("08:00:00")
    first, second = item["flights"]
    assert first["origin_name"] == "Hong Kong International Airport"
    assert first["destination_name"] == "Seattle-Tacoma International Airport"
    assert first["operating_airline"] == "Horizon Air" and first["airline"] == "Alaska"
    assert second["operating_airline"] is None and second["airline"] == "Alaska"


def test_empty_search_tries_gateway_and_checks_its_local_date(search):
    tomorrow = DAY + timedelta(days=1)

    def provider(params):
        pair = params["departure_id"], params["arrival_id"]
        if pair == ("HKG", "ANC"):
            return success(best_flights=[offer([leg("HKG", "ANC", "22:00", "23:30")], 700, 900)])
        if pair == ("ANC", "DUT"):
            assert params["outbound_date"] == tomorrow.isoformat()
            return success(
                other_flights=[
                    offer([leg("ANC", "DUT", "00:30", "02:30", tomorrow)], 200, 120),
                    offer([leg("ANC", "DUT", "02:00", "04:00", tomorrow)], 220, 120),
                    offer(
                        [leg("ANC", "HKG", "02:00", "12:00", tomorrow), leg("HKG", "DUT", "14:00", "18:00", tomorrow)],
                        500,
                        1700,
                    ),
                ]
            )
        return success(error="Google Flights hasn't returned any results for this query.")

    response, calls = search(provider)
    assert len(calls) == 3
    (item,) = response.json()["itineraries"]
    assert (item["total"], item["separate_at"], item["layover_minutes"]) == (920, 1, [150])
    assert item["elapsed_minutes"] == 1170


@pytest.mark.parametrize("upstream, expected", [(401, 503), (429, 429), (500, 502)])
def test_provider_failure_does_not_spend_more_quota(search, upstream, expected):
    response, calls = search(lambda _: httpx.Response(upstream))
    assert response.status_code == expected
    assert "test-key" not in response.text
    assert len(calls) == 1


def test_empty_nonstop_search_does_not_query_connections(search):
    response, calls = search(lambda _: success(), max_connections=0)
    assert response.json()["itineraries"] == []
    assert len(calls) == 1 and calls[0]["stops"] == "1"


def test_airport_change_and_missing_price_survive_an_incomplete_neighbor(search):
    valid = offer(
        [leg("HKG", "NRT", "07:00", "12:00"), leg("HND", "DUT", "18:00", "10:00")],
        None,
        1200,
        [{"id": "NRT", "duration": 360}],
    )
    response, calls = search(lambda _: success(other_flights=[{}, valid]))
    assert len(calls) == 1
    result = response.json()
    (item,) = result["itineraries"]
    assert set(result["places"]) == {"HKG", "NRT", "HND", "DUT"}
    assert item["layover_minutes"] == [360] and item["total"] is None


def test_incomplete_response_does_not_trigger_separate_searches(search):
    response, calls = search(lambda _: success(other_flights=[{"flights": []}]))
    assert response.status_code == 502 and len(calls) == 1
