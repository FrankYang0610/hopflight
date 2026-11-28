import MapKit
import SwiftUI

struct RouteMap: View {
    let origin: Airport?
    let destination: Airport?
    @State private var satellite = false
    @State private var camera: MapCameraPosition = .automatic
    @State private var overview: MKCoordinateRegion?

    private var markers: [Airport] {
        var seen = Set<String>()
        return [origin, destination].compactMap { $0 }.filter { $0.coordinate != nil && seen.insert($0.code).inserted }
    }

    var body: some View {
        Map(position: $camera, interactionModes: [.pan, .zoom]) {
            ForEach(markers) { airport in
                if let point = airport.coordinate {
                    Annotation(airport.code, coordinate: point) {
                        Image(systemName: airport.code == origin?.code ? "airplane.departure" : "airplane.arrival")
                            .font(.system(size: 9, weight: .semibold)).foregroundStyle(.white)
                            .frame(width: 16, height: 16)
                            .background(Color.flightBlue, in: Circle()).overlay(Circle().strokeBorder(.white, lineWidth: 1))
                            .accessibilityLabel(airport.code)
                    }
                }
            }
        }
        .mapStyle(satellite ? .imagery(elevation: .flat) : .standard(elevation: .realistic, pointsOfInterest: .excludingAll))
        .mapControls { }
        .task(id: markers) {
            if markers.isEmpty { await showOverview() }
            else { fitRoute() }
        }
        .accessibilityLabel("Route map")
        .overlay(alignment: .topTrailing) { mapTools.padding() }
    }

    @ViewBuilder private var mapTools: some View {
        let buttons = VStack(spacing: 12) {
            MapActionButton(title: satellite ? "Show street map" : "Show satellite map",
                            symbol: satellite ? "map" : "globe.asia.australia") { satellite.toggle() }
            if !markers.isEmpty {
                MapActionButton(title: "Fit route", symbol: "scope", action: fitRoute)
            }
        }
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: 0) { buttons }
        } else {
            buttons
        }
    }

    private func showOverview() async {
        if let overview { camera = .region(overview); return }
        // A time zone's representative city gives the initial map regional context without requesting GPS.
        let zone = TimeZone.current.identifier.split(separator: "/")
        guard zone.count >= 2, zone.first != "Etc" else { return }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = zone.last?.replacingOccurrences(of: "_", with: " ")
        request.resultTypes = .address
        guard let result = try? await MKLocalSearch(request: request).start(), !Task.isCancelled,
              let city = result.mapItems.first else { return }
        let center: CLLocationCoordinate2D
        if #available(iOS 26, *) { center = city.location.coordinate } else { center = city.placemark.coordinate }
        let region = MKCoordinateRegion(center: center, latitudinalMeters: 65_000, longitudinalMeters: 65_000)
        overview = region
        if !camera.positionedByUser { camera = .region(region) }
    }

    private func fitRoute() {
        let points = markers.compactMap { $0.coordinate.map(MKMapPoint.init) }
        guard let bounds = MKMapRect(enclosing: points) else { return }
        var region = MKCoordinateRegion(bounds)
        region.span.latitudeDelta = min(175, max(3, region.span.latitudeDelta * 1.4))
        region.span.longitudeDelta = min(360, max(4, region.span.longitudeDelta * 1.35))
        camera = .region(region)
    }
}

extension MKMapRect {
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
