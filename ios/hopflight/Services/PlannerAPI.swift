import Foundation
import FirebaseAppCheck
import FirebaseCore

enum PlannerError: LocalizedError {
    case setup, verification, response, service(String)
    var errorDescription: String? {
        switch self {
        case .setup: "Add the Firebase configuration for this iOS app to search flights."
        case .verification: "App verification failed. Check this installation's App Check registration."
        case .response: "The flight service returned an unreadable response."
        case .service(let message): message
        }
    }
}

private final class GatewaySessionDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

enum PlannerAPI {
    private static let endpoint = URL(string: "https://hopflight-mobile-411750161516.asia-east2.run.app/api/v1/planner/routes")!
    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 400
        config.timeoutIntervalForResource = 410
        return URLSession(configuration: config, delegate: GatewaySessionDelegate(), delegateQueue: nil)
    }()

    static func search(_ query: FlightSearch) async throws -> [Itinerary] {
        guard let origin = query.origin, let destination = query.destination, query.isReady else {
            throw PlannerError.service("Choose two different airports.")
        }
        guard FirebaseApp.app() != nil else { throw PlannerError.setup }
        let token: AppCheckToken
        do { token = try await AppCheck.appCheck().token(forcingRefresh: false) }
        catch { try Task.checkCancellation(); throw PlannerError.verification }
        try Task.checkCancellation()
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue(token.token, forHTTPHeaderField: "X-Firebase-AppCheck")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "origin": origin.code, "destination": destination.code, "departure_date": FlightTime.day(query.date),
            "adults": query.adults, "cabin_class": query.cabin.rawValue, "max_connections": query.maxStops,
        ])
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw PlannerError.response }
        guard (200..<300).contains(http.statusCode) else {
            let error = try? JSONDecoder().decode(ServiceError.self, from: data)
            throw PlannerError.service(error?.detail ?? "Flight service returned HTTP \(http.statusCode).")
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(SearchResponse.self, from: data).results(for: query)
    }
}

private struct ServiceError: Decodable { let detail: String }

struct SearchResponse: Decodable {
    struct Place: Decodable {
        let name, cityName, timeZone: String?
        let latitude, longitude: Double?
    }
    struct Segment: Decodable {
        let origin, destination, departureLocal, arrivalLocal: String
        let originName, destinationName, number, operatingAirline, airline: String?
    }
    struct Offer: Decodable {
        let flights: [Segment]
        let layoverMinutes: [Int?]
        let elapsedMinutes: Int
        let total, separateAt: Int?
        let currency: String
    }
    let places: [String: Place]
    let itineraries: [Offer]

    func results(for query: FlightSearch, checkedAt: Date = .now) -> [Itinerary] {
        func airport(_ code: String, _ label: String?) -> Airport {
            let place = places[code]
            return Airport(code: code, name: label.flatMap { $0.isEmpty ? nil : $0 } ?? place?.name ?? "",
                           city: place?.cityName ?? "", zone: place?.timeZone, latitude: place?.latitude, longitude: place?.longitude)
        }
        return itineraries.enumerated().compactMap { index, offer in
            let legs = offer.flights.map {
                FlightLeg(from: airport($0.origin, $0.originName), to: airport($0.destination, $0.destinationName),
                          departure: $0.departureLocal, arrival: $0.arrivalLocal, number: $0.number ?? "",
                          airline: $0.operatingAirline.flatMap { $0.isEmpty ? nil : $0 } ?? $0.airline ?? "",
                          hasOperatingCarrier: $0.operatingAirline?.isEmpty == false)
            }
            guard !legs.isEmpty else { return nil }
            return Itinerary(id: index, legs: legs, minutes: offer.elapsedMinutes, total: offer.total,
                             currency: offer.currency, layovers: offer.layoverMinutes, separateAt: offer.separateAt,
                             fareCheckedAt: checkedAt, adults: query.adults, cabin: query.cabin)
        }
    }
}
