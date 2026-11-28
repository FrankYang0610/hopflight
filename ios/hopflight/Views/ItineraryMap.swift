import MapKit
import SwiftUI

struct ItineraryMap: UIViewRepresentable {
    let itinerary: Itinerary
    let topInset: CGFloat
    var interactive = false
    var fitRequest = 0

    func makeUIView(context: Context) -> Canvas {
        let map = Canvas()
        map.preferredConfiguration = MKImageryMapConfiguration(elevationStyle: .flat)
        map.isScrollEnabled = interactive
        map.isZoomEnabled = interactive
        map.isRotateEnabled = interactive
        map.isPitchEnabled = false
        map.showsCompass = false
        map.delegate = map
        return map
    }

    func updateUIView(_ map: Canvas, context: Context) {
        let endpoints = itinerary.legs.flatMap { [$0.from, $0.to] }
        if map.endpoints != endpoints {
            map.endpoints = endpoints
            map.removeAnnotations(map.annotations)
            map.removeOverlays(map.overlays)
            var seen = Set<String>()
            for airport in endpoints {
                guard let coordinate = airport.coordinate, seen.insert(airport.code).inserted else { continue }
                let pin = Stop()
                pin.coordinate = coordinate
                pin.title = airport.code
                if airport.code == endpoints.first?.code { pin.role = .departure }
                else if airport.code == endpoints.last?.code { pin.role = .arrival }
                map.addAnnotation(pin)
            }
            let paths = itinerary.legs.compactMap { leg -> MKGeodesicPolyline? in
                guard let start = leg.from.coordinate, let end = leg.to.coordinate else { return nil }
                return MKGeodesicPolyline(coordinates: [start, end], count: 2)
            }
            map.addOverlays(paths)
            var points = endpoints.compactMap { $0.coordinate.map(MKMapPoint.init) }
            for path in paths {
                points += stride(from: 0, to: path.pointCount, by: max(1, path.pointCount / 128)).map { path.points()[$0] }
            }
            map.routeBounds = MKMapRect(enclosing: points)
            map.fittedSize = .zero
        }
        if map.topInset != topInset || map.fitRequest != fitRequest {
            map.topInset = topInset
            map.fitRequest = fitRequest
            map.fittedSize = .zero
        }
        map.setNeedsLayout()
    }

    final class Stop: MKPointAnnotation {
        enum Role: String {
            case departure = "airplane.departure", transfer = "arrow.triangle.2.circlepath", arrival = "airplane.arrival"
        }
        var role = Role.transfer
    }

    final class Canvas: MKMapView, MKMapViewDelegate {
        var endpoints: [Airport] = []
        var routeBounds: MKMapRect?
        var topInset: CGFloat = 0
        var fitRequest = 0
        var fittedSize = CGSize.zero

        override func layoutSubviews() {
            super.layoutSubviews()
            guard bounds.width > 0, bounds.height > 0, bounds.size != fittedSize, let routeBounds else { return }
            fittedSize = bounds.size
            let top = isScrollEnabled ? topInset + 16 : max(topInset + 12, bounds.height * 0.42)
            if isScrollEnabled && camera.heading != 0 {
                let northUp = camera
                northUp.heading = 0
                setCamera(northUp, animated: false)
            }
            setVisibleMapRect(routeBounds, edgePadding: .init(top: top, left: 36, bottom: 44, right: 36), animated: false)
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            guard let path = overlay as? MKPolyline else { return MKOverlayRenderer(overlay: overlay) }
            let line = MKPolylineRenderer(polyline: path)
            line.strokeColor = .systemBlue
            line.lineWidth = 3
            line.lineCap = .round
            return line
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let stop = annotation as? Stop, let code = stop.title else { return nil }
            let pin = MKAnnotationView(annotation: stop, reuseIdentifier: nil)
            pin.displayPriority = .required
            pin.collisionMode = .none
            let size = CGSize(width: 34, height: 29)
            let symbolY: CGFloat = stop.role == .departure ? 21 : 8
            pin.image = UIGraphicsImageRenderer(size: size).image { _ in
                let circle = UIBezierPath(ovalIn: CGRect(x: 9.5, y: symbolY - 7.5, width: 15, height: 15))
                UIColor.systemBlue.setFill()
                circle.fill()
                UIColor.white.setStroke()
                circle.lineWidth = 1
                circle.stroke()
                let configuration = UIImage.SymbolConfiguration(pointSize: 9, weight: .semibold)
                if let icon = UIImage(systemName: stop.role.rawValue, withConfiguration: configuration)?.withTintColor(.white, renderingMode: .alwaysOriginal) {
                    icon.draw(at: CGPoint(x: 17 - icon.size.width / 2, y: symbolY - icon.size.height / 2))
                }
                let label = NSAttributedString(string: code, attributes: [.font: UIFont.systemFont(ofSize: 9, weight: .bold),
                    .foregroundColor: UIColor.white, .strokeColor: UIColor.black.withAlphaComponent(0.8), .strokeWidth: -3])
                label.draw(at: CGPoint(x: (size.width - label.size().width) / 2, y: stop.role == .departure ? 0 : 17))
            }
            pin.centerOffset.y = size.height / 2 - symbolY
            pin.isAccessibilityElement = true
            switch stop.role {
            case .departure: pin.accessibilityLabel = "Departure from \(code)"
            case .transfer: pin.accessibilityLabel = "Transfer at \(code)"
            case .arrival: pin.accessibilityLabel = "Arrival at \(code)"
            }
            return pin
        }
    }
}
