import Foundation
import SwiftData

@Model
final class SavedTrip {
    @Attribute(.unique) var key: String
    var savedAt: Date
    private var snapshot: Data

    init(_ itinerary: Itinerary) throws {
        key = itinerary.bookmarkKey
        savedAt = .now
        snapshot = try JSONEncoder().encode(itinerary)
    }

    func itinerary() throws -> Itinerary {
        try JSONDecoder().decode(Itinerary.self, from: snapshot)
    }
}
