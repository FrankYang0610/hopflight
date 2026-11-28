import SwiftUI
import SwiftData

struct ItineraryView: View {
    let itinerary: Itinerary
    let openedFromSaved: Bool
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var bookmarks: [SavedTrip]
    @State private var bookmarkError: String?
    @State private var expandedMap = false

    init(itinerary: Itinerary, openedFromSaved: Bool = false) {
        self.itinerary = itinerary
        self.openedFromSaved = openedFromSaved
        let key = itinerary.bookmarkKey
        _bookmarks = Query(filter: #Predicate<SavedTrip> { $0.key == key })
    }

    var body: some View {
        GeometryReader { geometry in
            if #available(iOS 26, *) {
                itineraryContent(topInset: geometry.safeAreaInsets.top).scrollEdgeEffectStyle(.soft, for: .top)
            } else {
                itineraryContent(topInset: geometry.safeAreaInsets.top).toolbarBackground(.visible, for: .navigationBar)
            }
        }
        .navigationTitle("Itinerary").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Expand route map", systemImage: "arrow.up.left.and.arrow.down.right") { expandedMap = true }
            }
        }
        .fullScreenCover(isPresented: $expandedMap) { ExpandedRouteMap(itinerary: itinerary) }
        .alert("Couldn't update saved trips", isPresented: Binding(
            get: { bookmarkError != nil }, set: { if !$0 { bookmarkError = nil } }
        )) { Button("OK") {} } message: { Text(bookmarkError ?? "") }
    }

    private func toggleBookmark() {
        let existing = bookmarks.first
        do {
            if let existing { modelContext.delete(existing) }
            else { modelContext.insert(try SavedTrip(itinerary)) }
            try modelContext.save()
            if existing != nil && openedFromSaved { dismiss() }
        } catch {
            modelContext.rollback()
            bookmarkError = error.localizedDescription
        }
    }

    private func itineraryContent(topInset: CGFloat) -> some View {
        let airportCodes = itinerary.airports.map(\.code)
        return ScrollView {
            VStack(spacing: 0) {
                ItineraryMap(itinerary: itinerary, topInset: topInset)
                    .frame(height: 256 + topInset)

                VStack(alignment: .leading, spacing: 20) {
                    if let first = itinerary.legs.first, let last = itinerary.legs.last {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 12) {
                                Text("\(first.from.code) → \(last.to.code)")
                                    .font(.largeTitle.bold()).fontWidth(.condensed)
                                Spacer(minLength: 0)
                                MapActionButton(title: bookmarks.isEmpty ? "Save trip" : "Remove saved trip",
                                                symbol: bookmarks.isEmpty ? "bookmark" : "bookmark.fill",
                                                action: toggleBookmark)
                                    .accessibilityIdentifier("itineraryBookmark")
                            }
                            tripSummary.accessibilityIdentifier("itineraryDuration")
                            fare.accessibilityIdentifier("itineraryFare")
                            if openedFromSaved, itinerary.total != nil {
                                Text("Fare checked \(itinerary.fareCheckedAt.formatted(date: .abbreviated, time: .shortened)) · \(itinerary.adults) \(itinerary.adults == 1 ? "adult" : "adults") · \(itinerary.cabin.title)")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Divider()
                    ForEach(itinerary.legs.indices, id: \.self) { index in
                        if index > 0 {
                            Label(itinerary.connection(before: index), systemImage: "clock")
                                .font(.subheadline.weight(.medium))
                                .frame(maxWidth: .infinity, alignment: .leading).padding(12)
                                .background(Color.flightSurface, in: RoundedRectangle(cornerRadius: 10))
                        }
                        FlightTimeline(leg: itinerary.legs[index], airportCodes: airportCodes)
                    }
                }.padding(20).frame(maxWidth: 660)
            }.frame(maxWidth: .infinity)
        }.ignoresSafeArea(.container, edges: .top)
    }

    private var tripSummary: some View {
        Text("\(itinerary.stopCount) · \(FlightTime.duration(itinerary.minutes))").font(.subheadline).foregroundStyle(.secondary)
    }
    private var fare: some View { Text(itinerary.fare).font(.headline).foregroundStyle(Color.flightBlue) }
}

private struct ExpandedRouteMap: View {
    let itinerary: Itinerary
    @Environment(\.dismiss) private var dismiss
    @State private var fitRequest = 0

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                if #available(iOS 26, *) {
                    mapContent(topInset: geometry.safeAreaInsets.top).scrollEdgeEffectStyle(.soft, for: .top)
                } else {
                    mapContent(topInset: geometry.safeAreaInsets.top).toolbarBackground(.visible, for: .navigationBar)
                }
            }
            .navigationTitle("Route map").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close map", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fit route", systemImage: "scope") { fitRequest += 1 }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func mapContent(topInset: CGFloat) -> some View {
        ScrollView {
            ItineraryMap(itinerary: itinerary, topInset: topInset, interactive: true, fitRequest: fitRequest)
                .containerRelativeFrame([.horizontal, .vertical])
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .ignoresSafeArea(.container)
    }
}

private struct FlightTimeline: View {
    let leg: FlightLeg
    let airportCodes: [String]
    @ScaledMetric(relativeTo: .body) private var nameSpacing = 8.0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !leg.number.isEmpty || !leg.airline.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Image(systemName: "airplane").font(.caption).foregroundStyle(Color.flightBlue)
                    (Text(leg.number).bold() + Text(leg.airline.isEmpty ? "" : (leg.number.isEmpty ? "" : " · "))
                     + Text(leg.hasOperatingCarrier ? "Operated by " : "") + Text(leg.airline).bold()).font(.subheadline)
                }
            }
            VStack(spacing: 0) {
                stop(leg.from, time: leg.departure, departing: true)
                stop(leg.to, time: leg.arrival, departing: false)
            }
        }
    }

    private func stop(_ airport: Airport, time: String, departing: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Rectangle().fill(departing ? .clear : Color.flightBlue.opacity(0.45)).frame(width: 2, height: 11)
                Circle().strokeBorder(Color.flightBlue, lineWidth: 2).frame(width: 9, height: 9)
                Rectangle().fill(departing ? Color.flightBlue.opacity(0.45) : .clear).frame(width: 2)
            }.frame(width: 12)
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: nameSpacing) {
                    ZStack(alignment: .leading) {
                        // Reserve the width of the widest code in this itinerary.
                        ForEach(airportCodes.indices, id: \.self) { Text(airportCodes[$0]).hidden() }
                        Text(airport.code)
                    }.bold().fixedSize()
                    if !airport.name.isEmpty {
                        Text(airport.name).multilineTextAlignment(.leading)
                    }
                }.font(.body).accessibilityElement(children: .combine)
                Text(FlightTime.local(time, zone: airport.zone)).font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 4).padding(.bottom, departing ? 15 : 3)
        }.fixedSize(horizontal: false, vertical: true)
    }
}
