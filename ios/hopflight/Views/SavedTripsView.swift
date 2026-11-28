import SwiftUI
import SwiftData

struct SavedTripsView: View {
    @Binding var path: [Itinerary]
    @Query(sort: \SavedTrip.savedAt, order: .reverse) private var trips: [SavedTrip]
    @Environment(\.modelContext) private var modelContext
    @State private var deletionFailed = false

    var body: some View {
        NavigationStack(path: $path) {
            TabPageLayout(title: "Saved trips") {
                if trips.isEmpty {
                    ContentUnavailableView("No saved trips", systemImage: "bookmark",
                                           description: Text("Tap the bookmark on an itinerary to keep it here."))
                } else {
                    List {
                        ForEach(trips) { trip in
                            if let item = try? trip.itinerary(), let first = item.legs.first {
                                NavigationLink(value: item) {
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(item.path).font(.headline)
                                        Text("\(first.departure.prefix(10)) · \(FlightTime.clock(first.departure)) · \(item.stopCount)")
                                            .font(.subheadline).foregroundStyle(.secondary)
                                    }.padding(.vertical, 4)
                                }
                            } else {
                                Label("Couldn't read this itinerary", systemImage: "exclamationmark.circle")
                            }
                        }
                        .onDelete(perform: delete)
                    }
                    .listStyle(.plain)
                }
            }
            .navigationDestination(for: Itinerary.self) { ItineraryView(itinerary: $0, openedFromSaved: true) }
            .alert("Couldn't delete the trip", isPresented: $deletionFailed) { Button("OK") {} }
        }
    }

    private func delete(_ offsets: IndexSet) {
        let selected = offsets.map { trips[$0] }
        for trip in selected { modelContext.delete(trip) }
        do { try modelContext.save() }
        catch { modelContext.rollback(); deletionFailed = true }
    }
}
