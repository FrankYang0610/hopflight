import MapKit

enum AirportMapRole: String {
    case departure = "airplane.departure", transfer = "arrow.triangle.2.circlepath", arrival = "airplane.arrival"
}

struct SavedRoutes {
    var airports: [Airport] = []
    var roles: [String: AirportMapRole] = [:]
    var paths: [MKGeodesicPolyline] = []
    var bounds: MKMapRect?

    init() {}

    init(_ itineraries: [Itinerary]) async {
        let stops = itineraries.flatMap(\.legs).flatMap { [$0.from, $0.to] }
        var known: [String: Airport] = [:]
        for stop in stops where stop.coordinate != nil { known[stop.code] = stop }
        let missing = Set(stops.map(\.code)).subtracting(known.keys)
        let local = try? await AirportDirectory.shared.airports(withCodes: missing)
        for stop in local ?? [] where stop.coordinate != nil { known[stop.code] = stop }
        airports = known.values.sorted { $0.code < $1.code }

        var drawn: Set<[String]> = []
        for trip in itineraries {
            let stops = trip.airports
            for (index, stop) in stops.enumerated() {
                let role: AirportMapRole = index == 0 ? .departure : (index == stops.count - 1 ? .arrival : .transfer)
                // A shared airport that serves different roles is a connection on the overview.
                if let existing = roles[stop.code], existing != role { roles[stop.code] = .transfer }
                else { roles[stop.code] = role }
            }
            for leg in trip.legs {
                guard let start = known[leg.from.code]?.coordinate, let end = known[leg.to.code]?.coordinate,
                      drawn.insert([leg.from.code, leg.to.code].sorted()).inserted else { continue }
                paths.append(MKGeodesicPolyline(coordinates: [start, end], count: 2))
            }
        }
        bounds = MKMapRect(airports: airports, paths: paths)
    }
}
