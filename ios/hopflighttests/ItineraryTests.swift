import XCTest
import SwiftData
import MapKit
@testable import hopflight

final class ItineraryTests: XCTestCase {
    private func connectingFlights() throws -> SearchResponse {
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
        return try decoder.decode(SearchResponse.self, from: Data(response.utf8))
    }

    func testDecodedFlightsPreserveSeparateTicketsAndAirportLocalTimes() throws {
        let decoded = try connectingFlights()
        let itinerary = try XCTUnwrap(decoded.results(for: FlightSearch()).first)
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

    @MainActor
    func testSavedMapDrawsOnlyFlownLegsAcrossBookmarks() async throws {
        let response = try connectingFlights()
        let direct = SearchResponse.Segment(origin: "SEA", destination: "ANC", departureLocal: "", arrivalLocal: "",
                                            originName: nil, destinationName: nil, number: nil, operatingAirline: nil, airline: nil)
        let offer = SearchResponse.Offer(flights: [direct], layoverMinutes: [], elapsedMinutes: 210,
                                         total: nil, separateAt: nil, currency: "HKD")
        let trips = SearchResponse(places: response.places, itineraries: response.itineraries + [offer]).results(for: FlightSearch())
        let routes = await SavedRoutes(trips + [trips[0]])
        XCTAssertEqual(routes.airports.map(\.code), ["ANC", "HKG", "HND", "NRT", "SEA"])
        XCTAssertEqual(routes.roles["NRT"], .transfer)
        XCTAssertEqual(routes.roles["ANC"], .arrival)
        let segments = try routes.paths.map { path in
            try [path.points()[0], path.points()[path.pointCount - 1]].map { point in
                try XCTUnwrap(routes.airports.first { airport in
                    airport.coordinate.map { MKMapPoint($0).distance(to: point) < 100 } ?? false
                }).code
            }.joined(separator: "–")
        }
        XCTAssertEqual(segments.sorted(), ["HKG–NRT", "HND–ANC", "SEA–ANC"])
        XCTAssertLessThan(try XCTUnwrap(routes.bounds).width, MKMapRect.world.width / 2)
        let empty = await SavedRoutes([])
        XCTAssertTrue(empty.paths.isEmpty)
        XCTAssertNil(empty.bounds)
    }

    @MainActor
    func testPacificRouteFitsAboveTheSheetOnAFullScreenMap() throws {
        let airports = [
            Airport(code: "HKG", latitude: 22.31, longitude: 113.91),
            Airport(code: "ICN", latitude: 37.46, longitude: 126.44),
            Airport(code: "SEA", latitude: 47.45, longitude: -122.31),
            Airport(code: "ANC", latitude: 61.17, longitude: -149.99),
            Airport(code: "DUT", latitude: 53.90, longitude: -166.54)
        ]
        let paths = try zip(airports, airports.dropFirst()).map { from, to in
            MKGeodesicPolyline(coordinates: [try XCTUnwrap(from.coordinate), try XCTUnwrap(to.coordinate)], count: 2)
        }
        let bounds = try XCTUnwrap(MKMapRect(airports: airports, paths: paths))
        let surface = HomeMapSurface.Surface()
        surface.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        surface.content = HomeMapSurface(airports: airports, roles: [:], paths: paths, routeBounds: bounds,
                                         saved: true, satellite: false, fitRequest: 0, topInset: 60, bottomInset: 440)
        surface.layoutIfNeeded()

        let exposed = CGRect(x: 0, y: 60, width: 393, height: 352)
        XCTAssertEqual(surface.map.frame, surface.bounds)
        for airport in airports {
            let point = surface.map.convert(try XCTUnwrap(airport.coordinate), toPointTo: surface)
            XCTAssertTrue(exposed.insetBy(dx: 6, dy: 8).contains(point), airport.code)
        }
        let center = MKMapPoint(x: bounds.midX, y: bounds.midY)
        let onScreen = surface.map.convert(center.coordinate, toPointTo: surface)
        XCTAssertEqual(onScreen.x, exposed.midX, accuracy: 2)
        XCTAssertEqual(onScreen.y, exposed.midY, accuracy: 2)
    }

    @MainActor
    func testSavedItinerarySurvivesReopeningTheLocalStoreAndCanBeDeleted() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let configuration = ModelConfiguration(url: directory.appendingPathComponent("trips.store"), cloudKitDatabase: .none)
        func openStore() throws -> ModelContainer {
            try ModelContainer(for: SavedTrip.self, configurations: configuration)
        }
        let response = try connectingFlights()
        var query = FlightSearch()
        query.adults = 2
        query.cabin = .business
        let itinerary = try XCTUnwrap(response.results(for: query).first)
        do {
            let store = try openStore()
            store.mainContext.insert(try SavedTrip(itinerary))
            try store.mainContext.save()
        }
        do {
            let store = try openStore()
            let trips = try store.mainContext.fetch(FetchDescriptor<SavedTrip>())
            XCTAssertEqual(trips.count, 1)
            let trip = try XCTUnwrap(trips.first)
            XCTAssertEqual(try trip.itinerary(), itinerary)
            XCTAssertEqual(trip.key, response.results(for: query).first?.bookmarkKey)
            XCTAssertNotEqual(trip.key, response.results(for: FlightSearch()).first?.bookmarkKey)
            store.mainContext.delete(trip)
            try store.mainContext.save()
        }
        let reopened = try openStore()
        XCTAssertEqual(try reopened.mainContext.fetchCount(FetchDescriptor<SavedTrip>()), 0)
    }
}
