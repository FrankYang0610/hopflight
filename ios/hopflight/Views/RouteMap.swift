import MapKit
import SwiftData
import SwiftUI

struct RouteMap: View {
    let origin: Airport?
    let destination: Airport?
    let showsSavedRoutes: Bool
    let topInset: CGFloat
    let bottomInset: CGFloat
    @Query(sort: \SavedTrip.savedAt, order: .reverse) private var trips: [SavedTrip]
    @State private var savedRoutes = SavedRoutes()
    @State private var satellite = false
    @State private var fitRequest = 0

    private var searchMarkers: [Airport] {
        var seen = Set<String>()
        return [origin, destination].compactMap { $0 }.filter { $0.coordinate != nil && seen.insert($0.code).inserted }
    }

    private var visibleBounds: MKMapRect? {
        showsSavedRoutes ? savedRoutes.bounds : MKMapRect(airports: searchMarkers, paths: [])
    }

    var body: some View {
        let airports = showsSavedRoutes ? savedRoutes.airports : searchMarkers
        let roles = showsSavedRoutes ? savedRoutes.roles : Dictionary(uniqueKeysWithValues: airports.map {
            ($0.code, $0.code == origin?.code ? AirportMapRole.departure : .arrival)
        })
        HomeMapSurface(airports: airports, roles: roles, paths: showsSavedRoutes ? savedRoutes.paths : [],
                       routeBounds: visibleBounds, saved: showsSavedRoutes, satellite: satellite, fitRequest: fitRequest,
                       topInset: topInset, bottomInset: bottomInset)
        .ignoresSafeArea(.container)
        .task(id: trips.map(\.persistentModelID)) {
            let routes = await SavedRoutes(trips.compactMap { try? $0.itinerary() })
            if !Task.isCancelled { savedRoutes = routes }
        }
        .overlay(alignment: .topTrailing) {
            mapTools.padding()
        }
    }

    private var mapTools: some View {
        VStack(spacing: 12) {
            MapActionButton(title: satellite ? "Show street map" : "Show satellite map",
                            symbol: satellite ? "map" : "globe.asia.australia") { satellite.toggle() }
            if visibleBounds != nil {
                MapActionButton(title: "Fit route", symbol: "scope") { fitRequest += 1 }
            }
        }
    }
}

extension MKMapRect {
    init?(airports: [Airport], paths: [MKGeodesicPolyline]) {
        var points = airports.compactMap { $0.coordinate.map(MKMapPoint.init) }
        for path in paths {
            points += stride(from: 0, to: path.pointCount, by: max(1, path.pointCount / 128)).map { path.points()[$0] }
        }
        self.init(enclosing: points)
    }

    init?(enclosing points: [MKMapPoint]) {
        guard !points.isEmpty else { return nil }
        // Cut at the largest longitude gap so Pacific routes fit across the date line.
        let world = MKMapRect.world.width
        let xs = points.map { ($0.x.truncatingRemainder(dividingBy: world) + world).truncatingRemainder(dividingBy: world) }.sorted()
        var gap = 0.0, west = xs[0]
        for i in xs.indices {
            let next = i + 1 < xs.count ? xs[i + 1] : xs[0] + world
            if next - xs[i] > gap {
                gap = next - xs[i]
                west = next.truncatingRemainder(dividingBy: world)
            }
        }
        let ys = points.map(\.y)
        self = MKMapRect(x: west, y: ys.min()!, width: world - gap, height: ys.max()! - ys.min()!).insetBy(dx: -128, dy: -128)
    }
}
