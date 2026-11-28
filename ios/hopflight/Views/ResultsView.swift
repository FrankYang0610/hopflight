import SwiftUI

struct ResultsView: View {
    let search: FlightSearch
    @State private var results: [Itinerary]?
    @State private var issue: String?
    @State private var attempt = 0

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                if let origin = search.origin, let destination = search.destination {
                    HStack(spacing: 12) {
                        Text(origin.code)
                        Image(systemName: "arrow.right").font(.title3).foregroundStyle(.secondary)
                        Text(destination.code)
                    }.font(.largeTitle.bold()).fontWidth(.condensed)
                }
                Text("\(search.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())) · \(search.adults) \(search.adults == 1 ? "adult" : "adults") · \(search.cabin.title)")
                    .font(.subheadline).foregroundStyle(.secondary)
            }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
            Divider()
            if let issue {
                ContentUnavailableView {
                    Label("Couldn't load flights", systemImage: "exclamationmark.circle")
                } description: { Text(issue) } actions: {
                    Button("Try again") { self.issue = nil; attempt += 1 }.buttonStyle(.bordered)
                }
            } else if let results {
                if results.isEmpty {
                    ContentUnavailableView("No matching flights", systemImage: "airplane",
                                           description: Text("Try another date or allow more stops."))
                } else {
                    List(results) { item in
                        NavigationLink { ItineraryView(itinerary: item) } label: { FlightResultRow(itinerary: item) }
                            .listRowInsets(EdgeInsets(top: 14, leading: 20, bottom: 14, trailing: 16))
                    }.listStyle(.plain)
                }
            } else {
                ProgressView("Searching flights…").controlSize(.large).frame(maxHeight: .infinity)
            }
        }
        .navigationTitle("Flight results").navigationBarTitleDisplayMode(.inline)
        .task(id: attempt) {
            guard issue == nil, results == nil else { return }
            do {
                let items = try await PlannerAPI.search(search)
                try Task.checkCancellation()
                results = items
            } catch {
                if !Task.isCancelled { issue = error.localizedDescription }
            }
        }
    }
}

private struct FlightResultRow: View {
    let itinerary: Itinerary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack { times; Spacer(minLength: 12); fare }
                VStack(alignment: .leading, spacing: 4) { times; fare }
            }
            Text("\(itinerary.stopCount) · \(FlightTime.duration(itinerary.minutes))")
                .font(.subheadline.weight(.medium))
            Text(itinerary.path).font(.footnote).foregroundStyle(.secondary)
        }.accessibilityElement(children: .combine)
    }

    @ViewBuilder private var times: some View {
        if let first = itinerary.legs.first, let last = itinerary.legs.last {
            Text("\(FlightTime.clock(first.departure)) → \(FlightTime.clock(last.arrival))")
                .font(.title3.weight(.bold)).monospacedDigit()
        }
    }

    private var fare: some View {
        Text(itinerary.fare).font(.body.weight(.semibold)).foregroundStyle(Color.flightBlue)
    }
}
