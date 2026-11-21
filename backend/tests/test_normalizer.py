from datetime import timezone

from app.services.normalizer import normalize_offer, normalize_place, parse_duration_minutes


def test_parse_duration_minutes():
    assert parse_duration_minutes("PT2H35M") == 155
    assert parse_duration_minutes("P1DT1H") == 1500
    assert parse_duration_minutes("unknown") is None


def test_normalize_offer_converts_local_times_to_utc_and_keeps_offer_price():
    raw = {
        "id": "off_test",
        "total_amount": "425.50",
        "total_currency": "USD",
        "owner": {"name": "Example Air"},
        "slices": [
            {
                "id": "sli_test",
                "segments": [
                    {
                        "id": "seg_test",
                        "origin": {
                            "iata_code": "HKG",
                            "name": "Hong Kong International",
                            "time_zone": "Asia/Hong_Kong",
                            "iata_country_code": "HK",
                        },
                        "destination": {
                            "iata_code": "LAX",
                            "name": "Los Angeles International",
                            "time_zone": "America/Los_Angeles",
                            "iata_country_code": "US",
                        },
                        "departing_at": "2026-12-15T10:00:00",
                        "arriving_at": "2026-12-15T07:00:00",
                        "duration": "PT13H",
                        "operating_carrier": {"name": "Example Air", "iata_code": "EA"},
                        "operating_carrier_flight_number": "123",
                    }
                ],
            }
        ],
    }

    offer = normalize_offer(raw)
    segment = offer.slices[0].segments[0]

    assert offer.total_amount == 425.50
    assert offer.total_currency == "USD"
    assert segment.departure_time.tzinfo == timezone.utc
    assert segment.departure_time.isoformat() == "2026-12-15T02:00:00+00:00"
    assert segment.arrival_time.isoformat() == "2026-12-15T15:00:00+00:00"
    assert segment.operating_flight_number == "EA123"


def test_normalize_city_place_and_airports():
    raw = {
        "id": "cit_nyc_us",
        "type": "city",
        "name": "New York",
        "iata_code": "NYC",
        "iata_country_code": "US",
        "airports": [
            {
                "id": "arp_jfk_us",
                "iata_code": "JFK",
                "name": "John F Kennedy International",
                "time_zone": "America/New_York",
            }
        ],
    }
    place = normalize_place(raw)
    assert place is not None
    assert place.iata_code == "NYC"
    assert place.airports[0].iata_code == "JFK"
