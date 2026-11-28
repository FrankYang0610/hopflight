import XCTest
@testable import hopflight

final class ItineraryTests: XCTestCase {
    func testDecodedFlightsPreserveSeparateTicketsAndAirportLocalTimes() throws {
        let response = """
        {
          "places": {
            "HKG": {"time_zone": "Asia/Hong_Kong", "latitude": 22.3, "longitude": 113.9},
            "NRT": {"name": "Narita International", "time_zone": "Asia/Tokyo"},
            "HND": {"name": "Tokyo Haneda"},
            "ANC": {"time_zone": "America/Anchorage"}
          },
          "itineraries": [{
            "flights": [
              {"origin":"HKG","destination":"NRT","origin_name":"Hong Kong International","departure_local":"2026-07-01T08:00:00","arrival_local":"2026-07-01T13:00:00","number":"XX 1","airline":"Marketing carrier","operating_airline":"Operating carrier"},
              {"origin":"HND","destination":"ANC","departure_local":"2026-07-01T20:00:00","arrival_local":"2026-07-01T10:00:00","number":"XX 2","airline":"Second carrier"}
            ],
            "elapsed_minutes":1140,"layover_minutes":[420],"separate_at":1,"total":12000,"currency":"HKD"
          }]
        }
        """
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let decoded = try decoder.decode(SearchResponse.self, from: Data(response.utf8))
        let itinerary = try XCTUnwrap(decoded.results().first)
        XCTAssertEqual(itinerary.path, "HKG → NRT → HND → ANC")
        XCTAssertEqual(itinerary.connection(before: 1), "Self-transfer · NRT → HND · 7h")
        XCTAssertEqual(itinerary.total, 12000)
        XCTAssertEqual(itinerary.legs[0].from.name, "Hong Kong International")
        XCTAssertEqual(itinerary.legs[0].to.name, "Narita International")
        XCTAssertEqual(itinerary.legs.map(\.airline), ["Operating carrier", "Second carrier"])
        let first = itinerary.legs[0], last = itinerary.legs[1]
        XCTAssertNotNil(first.from.coordinate)
        XCTAssertEqual(FlightTime.local(first.departure, zone: first.from.zone), "07/01/2026 08:00 (Asia/Hong Kong GMT+08:00)")
        XCTAssertEqual(FlightTime.local(last.arrival, zone: last.to.zone), "07/01/2026 10:00 (America/Anchorage GMT-08:00)")
    }
}
