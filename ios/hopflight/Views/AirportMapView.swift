import MapKit

class AirportMapView: MKMapView, MKMapViewDelegate {
    var placesDepartureLabelAbove = true

    final class Stop: MKPointAnnotation {
        var role = AirportMapRole.transfer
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
        let labelAbove = placesDepartureLabelAbove && stop.role == .departure
        let symbolY: CGFloat = labelAbove ? 21 : 8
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
            label.draw(at: CGPoint(x: (size.width - label.size().width) / 2, y: labelAbove ? 0 : 17))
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
