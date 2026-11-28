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
                let pin = AirportMapView.Stop()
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
            map.routeBounds = MKMapRect(airports: endpoints, paths: paths)
            map.fittedSize = .zero
        }
        if map.topInset != topInset || map.fitRequest != fitRequest {
            map.topInset = topInset
            map.fitRequest = fitRequest
            map.fittedSize = .zero
        }
        map.setNeedsLayout()
    }

    final class Canvas: AirportMapView {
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
    }
}
