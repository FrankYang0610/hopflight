import pytest
from app.planner.network import Network


@pytest.fixture
def sample_records():
    # A small provider response for deterministic timezone, routing and API error tests.
    stations = {
        "HKG": ("Hong Kong", "Asia/Hong_Kong", ["SEA", "TPE"]),
        "SEA": ("Seattle", "America/Los_Angeles", ["ANC"]),
        "ANC": ("Anchorage", "America/Anchorage", ["DUT"]),
        "DUT": ("Unalaska", "America/Anchorage", []),
        "JFK": ("New York", "America/New_York", []),
        "TPE": ("Taipei", "Asia/Taipei", ["KIX"]),
        "KIX": ("Osaka", "Asia/Tokyo", []),
    }
    return {
        code: {
            "name": city,
            "city_name": city,
            "country_code": None,
            "country": None,
            "timezone": zone,
            "latitude": None,
            "longitude": None,
            "routes": [{"iata": target, "min": 120} for target in destinations],
        }
        for code, (city, zone, destinations) in stations.items()
    }


@pytest.fixture
def sample_network(sample_records):
    return Network(sample_records)
