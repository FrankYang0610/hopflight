import Foundation

actor AirportDirectory {
    static let shared = AirportDirectory()
    private var entries: [Entry]?

    func airports(withCodes codes: Set<String>) throws -> [Airport] {
        guard !codes.isEmpty else { return [] }
        return try load().compactMap { codes.contains($0.airport.code) ? $0.airport : nil }
    }

    func suggestions(for query: String) async throws -> [Airport] {
        let term = Self.fold(query.trimmingCharacters(in: .whitespacesAndNewlines))
        guard term.count >= 2 else { return [] }
        let index = try load()
        try Task.checkCancellation()
        return index.filter { $0.searchable.contains(term) }.sorted {
            func rank(_ entry: Entry) -> Int {
                if entry.airport.code.lowercased() == term { return 0 }
                return entry.city == term ? 1 : 2
            }
            return (rank($0), -$0.destinations, $0.airport.code) < (rank($1), -$1.destinations, $1.airport.code)
        }.prefix(12).map(\.airport)
    }

    private func load() throws -> [Entry] {
        if let entries { return entries }
        guard let url = Bundle.main.url(forResource: "airline_routes", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        let airports = try JSONDecoder().decode([String: Record].self, from: data)
        let result = airports.map { code, row in
            let airport = Airport(code: code, name: row.name, city: row.city, zone: row.zone,
                                  latitude: row.latitude, longitude: row.longitude)
            return Entry(airport: airport, city: Self.fold(row.city), destinations: row.destinations,
                         searchable: Self.fold([code, row.city, row.name, row.country].joined(separator: " ")))
        }
        entries = result
        return result
    }

    private static func fold(_ value: String) -> String {
        value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    private struct Entry {
        let airport: Airport
        let city: String
        let destinations: Int
        let searchable: String
    }

    private struct Record: Decodable {
        let name, city, country: String
        let zone: String?
        let latitude, longitude: Double?
        let destinations: Int
        enum CodingKeys: String, CodingKey {
            case name, country, latitude, longitude, routes, city = "city_name", zone = "timezone"
        }
        init(from decoder: Decoder) throws {
            let row = try decoder.container(keyedBy: CodingKeys.self)
            name = try row.decodeIfPresent(String.self, forKey: .name) ?? ""
            city = try row.decodeIfPresent(String.self, forKey: .city) ?? ""
            country = try row.decodeIfPresent(String.self, forKey: .country) ?? ""
            zone = try row.decodeIfPresent(String.self, forKey: .zone)
            func coordinate(_ key: CodingKeys) -> Double? {
                if let number = try? row.decode(Double.self, forKey: key) { return number }
                return (try? row.decode(String.self, forKey: key)).flatMap(Double.init)
            }
            latitude = coordinate(.latitude)
            longitude = coordinate(.longitude)
            destinations = (try? row.nestedUnkeyedContainer(forKey: .routes).count) ?? 0
        }
    }
}
