import Foundation
import CoreLocation

struct Airport: Identifiable, Hashable, Codable {
    let code: String
    var name: String = ""
    var city: String = ""
    var zone: String?
    var latitude: Double?
    var longitude: Double?

    var id: String { code }
    var label: String { city.isEmpty ? (name.isEmpty ? code : name) : city }
    var coordinate: CLLocationCoordinate2D? {
        guard let latitude, let longitude else { return nil }
        let point = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        return CLLocationCoordinate2DIsValid(point) ? point : nil
    }
}

struct FlightSearch: Hashable {
    var origin: Airport?
    var destination: Airport?
    var date = Calendar.current.date(byAdding: .day, value: 1, to: .now) ?? .now
    var adults = 1
    var maxStops = 4
    var cabin = Cabin.economy

    var stopLimit: String {
        switch maxStops {
        case 0: "Nonstop"
        case 1: "Up to 1 stop"
        default: "Up to \(maxStops) stops"
        }
    }

    var isReady: Bool {
        guard let origin, let destination else { return false }
        return origin.code != destination.code
    }
}

enum Cabin: String, CaseIterable, Codable {
    case economy, premiumEconomy = "premium_economy", business, first

    var title: String {
        switch self {
        case .economy: "Economy"
        case .premiumEconomy: "Premium economy"
        case .business: "Business"
        case .first: "First"
        }
    }
}

struct Itinerary: Identifiable, Codable, Hashable {
    let id: Int
    let legs: [FlightLeg]
    let minutes: Int
    let total: Int?
    let currency: String
    let layovers: [Int?]
    let separateAt: Int?
    let fareCheckedAt: Date
    let adults: Int
    let cabin: Cabin

    // The API numbers offers within a single response. Identify a bookmark across searches.
    var bookmarkKey: String {
        let segments = legs.map { leg in
            [leg.from.code, leg.to.code, leg.departure, leg.arrival, leg.number, leg.airline]
                .joined(separator: "\u{1F}")
        }
        return (segments + [String(separateAt ?? -1), String(adults), cabin.rawValue]).joined(separator: "\u{1E}")
    }

    var airports: [Airport] {
        var stops: [Airport] = []
        for leg in legs {
            if stops.last?.code != leg.from.code { stops.append(leg.from) }
            stops.append(leg.to)
        }
        return stops
    }

    var path: String { airports.map(\.code).joined(separator: " → ") }
    var fare: String { total.map { "\(currency) \($0.formatted(.number))" } ?? "Price unavailable" }
    var stopCount: String {
        switch legs.count {
        case 1: "Nonstop"
        case 2: "1 stop"
        default: "\(legs.count - 1) stops"
        }
    }

    func connection(before index: Int) -> String {
        let arrival = legs[index - 1].to.code
        let departure = legs[index].from.code
        var text = arrival == departure ? "Layover at \(departure)" : "Change airports · \(arrival) → \(departure)"
        if separateAt == index {
            text = arrival == departure ? "Self-transfer at \(departure)" : "Self-transfer · \(arrival) → \(departure)"
        }
        if layovers.indices.contains(index - 1), let minutes = layovers[index - 1] {
            text += " · \(FlightTime.duration(minutes))"
        }
        return text
    }
}

struct FlightLeg: Codable, Hashable {
    let from: Airport
    let to: Airport
    let departure: String
    let arrival: String
    let number: String
    let airline: String
    let hasOperatingCarrier: Bool
}

enum FlightTime {
    static func clock(_ timestamp: String) -> String {
        guard let time = timestamp.split(separator: "T").dropFirst().first else { return timestamp }
        return String(time.prefix(5))
    }

    static func duration(_ minutes: Int) -> String {
        let hours = minutes / 60
        let rest = minutes % 60
        if hours == 0 { return "\(rest)m" }
        return rest == 0 ? "\(hours)h" : "\(hours)h \(rest)m"
    }

    static func day(_ date: Date) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = .current
        format.dateFormat = "yyyy-MM-dd"
        return format.string(from: date)
    }

    static func local(_ timestamp: String, zone: String?) -> String {
        let parts = timestamp.split(separator: "T")
        guard parts.count == 2 else { return timestamp }
        let date = parts[0].split(separator: "-")
        guard date.count == 3 else { return timestamp }
        let clock = "\(date[1])/\(date[2])/\(date[0]) \(parts[1].prefix(5))"
        guard let zone, let tz = TimeZone(identifier: zone) else { return "\(clock) (local time)" }
        let zoneLabel = zone.replacingOccurrences(of: "_", with: " ")

        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = tz
        format.dateFormat = "MM/dd/yyyy HH:mm"
        guard let instant = format.date(from: clock) else { return "\(clock) (\(zoneLabel))" }
        let offset = tz.secondsFromGMT(for: instant) / 60
        let gmt = String(format: "GMT%@%02d:%02d", offset < 0 ? "-" : "+", abs(offset) / 60, abs(offset) % 60)
        return "\(clock) (\(zoneLabel) \(gmt))"
    }
}
