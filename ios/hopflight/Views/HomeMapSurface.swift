import MapKit
import SwiftUI

struct HomeMapSurface: UIViewRepresentable {
    let airports: [Airport]
    let roles: [String: AirportMapRole]
    let paths: [MKGeodesicPolyline]
    let routeBounds: MKMapRect?
    let saved: Bool
    let satellite: Bool
    let fitRequest: Int
    let topInset: CGFloat
    let bottomInset: CGFloat

    func makeUIView(context: Context) -> Surface { Surface() }

    func updateUIView(_ view: Surface, context: Context) {
        let previous = view.content
        view.content = self
        let map = view.map
        if previous?.satellite != satellite {
            let standard = MKStandardMapConfiguration(elevationStyle: .flat)
            standard.pointOfInterestFilter = .excludingAll
            map.preferredConfiguration = satellite ? MKImageryMapConfiguration(elevationStyle: .flat) : standard
        }
        let pinsChanged = previous?.airports != airports || previous?.roles != roles
        if pinsChanged {
            map.removeAnnotations(map.annotations)
            map.addAnnotations(airports.compactMap { airport in
                guard let coordinate = airport.coordinate else { return nil }
                let pin = AirportMapView.Stop()
                pin.title = airport.code
                pin.coordinate = coordinate
                pin.role = roles[airport.code] ?? .transfer
                return pin
            })
        }
        let pathsChanged = previous?.paths != paths
        if pathsChanged {
            map.removeOverlays(map.overlays)
            map.addOverlays(paths)
        }
        if pinsChanged || pathsChanged || previous?.saved != saved || previous?.fitRequest != fitRequest ||
            previous?.topInset != topInset || previous?.bottomInset != bottomInset {
            view.needsFit = true
            view.setNeedsLayout()
        }
    }

    final class Surface: UIView {
        let map = AirportMapView()
        var content: HomeMapSurface?
        var needsFit = true

        init() {
            super.init(frame: .zero)
            map.delegate = map
            map.placesDepartureLabelAbove = false
            map.accessibilityLabel = "Route map"
            map.isPitchEnabled = false
            map.isRotateEnabled = false
            map.showsCompass = false
            map.insetsLayoutMarginsFromSafeArea = false
            addSubview(map)
        }

        required init?(coder: NSCoder) { fatalError("Use init()") }

        override func layoutSubviews() {
            super.layoutSubviews()
            guard let content, bounds.width > 0, bounds.height > 0 else { return }
            guard needsFit || map.frame != bounds else { return }
            needsFit = false
            map.frame = bounds

            let top = max(safeAreaInsets.top, content.topInset)
            let bottom = max(safeAreaInsets.bottom, content.bottomInset)
            let visible = bounds.inset(by: UIEdgeInsets(top: top, left: safeAreaInsets.left,
                                                        bottom: bottom, right: safeAreaInsets.right))
            guard visible.width > 44, visible.height > 44 else { return }
            var target = content.routeBounds ?? .world
            if content.airports.count == 1, let coordinate = content.airports.first?.coordinate {
                let side = 120_000 / MKMetersPerMapPointAtLatitude(coordinate.latitude)
                target = MKMapRect(x: target.midX - side / 2, y: target.midY - side / 2, width: side, height: side)
            }
            let padded = visible.insetBy(dx: 18, dy: 20)
            let requestedScale = max(target.width / padded.width, target.height / padded.height)

            // MapKit fits a portrait camera more tightly than a pinch gesture allows.
            // Fit using the exposed map, then extend the same map at its fitted scale.
            UIView.performWithoutAnimation {
                map.layoutMargins = .zero
                map.frame.size.height = min(visible.height, bounds.width)
                map.layoutIfNeeded()
                func fit(at scale: CGFloat) {
                    let centerX = target.midX + (bounds.midX - visible.midX) * scale
                    let centerY = target.midY + (bounds.midY - visible.midY) * scale
                    let width = map.bounds.width * scale
                    let height = map.bounds.height * scale
                    map.setVisibleMapRect(MKMapRect(x: centerX - width / 2, y: centerY - height / 2,
                                                    width: width, height: height), animated: false)
                }
                fit(at: requestedScale)
                let fittedScale = map.visibleMapRect.width / map.bounds.width
                if abs(fittedScale - requestedScale) > requestedScale * 0.001 {
                    // Use the zoom limit reported by this map when positioning the route.
                    fit(at: fittedScale)
                }
                map.frame = bounds
                map.layoutIfNeeded()
                map.layoutMargins = UIEdgeInsets(top: top, left: safeAreaInsets.left,
                                                 bottom: bottom, right: safeAreaInsets.right)
            }
        }
    }
}
