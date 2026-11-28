import SwiftUI

struct SearchActionPlacement {
    var trailing: CGFloat = 20
    var bottom: CGFloat = 18
    var scale: CGFloat = 1

    init() {}

    init(corner: CGPoint, in sheet: GeometryProxy) {
        let bounds = sheet.frame(in: .global)
        guard bounds.width > 0 && sheet.size.width > 0 else { return }
        // A floating sheet is scaled on screen. Convert the window anchor to its local points.
        scale = sheet.size.width / bounds.width
        trailing = (bounds.maxX - corner.x) * scale
        bottom = (bounds.maxY - corner.y) * scale
    }
}

struct SearchPanel: View {
    @Binding var search: FlightSearch
    let collapsed: Bool
    var actionPlacement = SearchActionPlacement()
    var showResults: (Bool) -> Void = { _ in }

    private enum Page: Hashable {
        case options
        case results(FlightSearch)
    }

    @State private var path: [Page] = []
    @State private var picker: Endpoint?

    private var sameAirport: Bool { search.origin != nil && search.origin?.code == search.destination?.code }
    private var showingResults: Bool {
        if case .results = path.last { return true }
        return false
    }

    var body: some View {
        Group {
            if #available(iOS 26, *) {
                navigation.safeAreaBar(edge: .bottom, alignment: .trailing, spacing: 0) { continueAction }
            } else {
                navigation.safeAreaInset(edge: .bottom, alignment: .trailing, spacing: 0) { continueAction }
            }
        }
        .onChange(of: showingResults) { _, visible in showResults(visible) }
        .sheet(item: $picker) { endpoint in
            AirportPicker(endpoint: endpoint) { airport in
                if endpoint == .from { search.origin = airport } else { search.destination = airport }
            }
        }
    }

    private var navigation: some View {
        NavigationStack(path: $path) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Find flights").font(.system(.largeTitle, design: .rounded, weight: .bold)).tracking(-0.9)
                    .accessibilityAddTraits(.isHeader).padding(.horizontal, 20).frame(minHeight: 76)
                if !collapsed {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) { routeFields }
                            .padding(.horizontal, 20).padding(.vertical, 8)
                    }.scrollBounceBehavior(.basedOnSize)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .navigationDestination(for: Page.self) { page in
                switch page {
                case .options:
                    SearchOptions(search: $search).navigationTitle("Flight options").navigationBarTitleDisplayMode(.inline)
                case .results(let query):
                    ResultsView(search: query)
                }
            }
        }
    }

    @ViewBuilder private var continueAction: some View {
        if !collapsed && !showingResults {
            let button = Button(action: submit) {
                HStack(spacing: 8) {
                    Text("Continue")
                    Image(systemName: "arrow.forward").accessibilityHidden(true)
                }.font(.headline).padding(.vertical, 5)
            }
            Group {
                if #available(iOS 26, *) { button.buttonStyle(.glassProminent) }
                else { button.buttonStyle(.borderedProminent) }
            }
            .controlSize(.extraLarge).buttonBorderShape(.capsule).tint(.flightBlue)
            .scaleEffect(actionPlacement.scale, anchor: .bottomTrailing)
            .padding(.trailing, actionPlacement.trailing).padding(.bottom, actionPlacement.bottom)
        }
    }

    private func submit() {
        if search.isReady { path.append(.results(search)) }
        else { picker = search.origin == nil ? .from : .to }
    }

    @ViewBuilder private var routeFields: some View {
        HStack(alignment: .airportCodeCenter, spacing: 8) {
            endpointButton(.from, search.origin)
            MapActionButton(title: "Swap airports", symbol: "arrow.left.arrow.right") {
                let previous = search.origin
                search.origin = search.destination
                search.destination = previous
            }
            .alignmentGuide(.airportCodeCenter) { $0[VerticalAlignment.center] }
            endpointButton(.to, search.destination)
        }
        if sameAirport { Text("Choose two different airports.").font(.footnote).foregroundStyle(.secondary) }
        DatePicker(selection: $search.date, in: Calendar.current.startOfDay(for: .now)..., displayedComponents: .date) {
            Label("Departure", systemImage: "calendar")
        }.datePickerStyle(.compact).accessibilityIdentifier("Departure")
        NavigationLink(value: Page.options) {
            HStack(spacing: 12) {
                Image(systemName: "slider.horizontal.3").font(.title3)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Search options").font(.caption).foregroundStyle(.secondary)
                    Text("\(search.adults) \(search.adults == 1 ? "adult" : "adults") · \(search.cabin.title) · \(search.stopLimit)")
                        .font(.subheadline.weight(.semibold))
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
            }.frame(minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("searchOptions")
    }

    private func endpointButton(_ endpoint: Endpoint, _ airport: Airport?) -> some View {
        let isOrigin = endpoint == .from
        return Button { picker = endpoint } label: {
            VStack(alignment: isOrigin ? .leading : .trailing, spacing: 4) {
                Text(airport?.code ?? endpoint.rawValue)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold)).tracking(-1)
                    .alignmentGuide(.airportCodeCenter) { $0[VerticalAlignment.center] }
                HStack(spacing: 3) {
                    Text(airport?.label ?? "Select airport").lineLimit(2)
                    Image(systemName: "chevron.right").font(.caption2.weight(.semibold))
                }.font(.subheadline).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: isOrigin ? .leading : .trailing)
            .multilineTextAlignment(isOrigin ? .leading : .trailing).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier(isOrigin ? "origin" : "destination")
        .accessibilityLabel("\(endpoint.rawValue), \(airport.map { "\($0.code), \($0.label)" } ?? "Select airport")")
    }
}

private extension VerticalAlignment {
    enum AirportCodeCenter: AlignmentID {
        static func defaultValue(in dimensions: ViewDimensions) -> CGFloat { dimensions[VerticalAlignment.center] }
    }
    static let airportCodeCenter = VerticalAlignment(AirportCodeCenter.self)
}

