import SwiftUI

struct SearchView: View {
    @State private var search = FlightSearch()
    @State private var panelPresented = true
    @State private var detent = Self.searchHeight
    @State private var detentBeforeResults: PresentationDetent?
    @State private var panelHeight: CGFloat = 0
    @Environment(\.horizontalSizeClass) private var widthClass

    private static let collapsedHeight = PresentationDetent.height(78)
    private static let searchHeight = PresentationDetent.fraction(0.55)
    private var airports: [Airport] { [search.origin, search.destination].compactMap { $0 } }

    var body: some View {
        Group {
            if widthClass == .regular {
                map.inspector(isPresented: $panelPresented) {
                    SearchPanel(search: $search, collapsed: false)
                        .inspectorColumnWidth(min: 300, ideal: 360, max: 440)
                }
            } else {
                GeometryReader { window in
                    let corner = CGPoint(x: window.safeAreaInsets.leading + window.size.width - 28,
                                         y: window.safeAreaInsets.top + window.size.height + window.safeAreaInsets.bottom - 28)
                    map.sheet(isPresented: $panelPresented) {
                        GeometryReader { sheet in
                            SearchPanel(search: $search, collapsed: sheet.size.height < 150,
                                        actionPlacement: SearchActionPlacement(corner: corner, in: sheet), showResults: setResultsVisible)
                        }
                        .ignoresSafeArea(.container, edges: detentBeforeResults == nil ? .bottom : [])
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { panelHeight = $0 }
                        .presentationDetents([Self.collapsedHeight, Self.searchHeight, .large], selection: $detent)
                        .presentationBackgroundInteraction(.enabled(upThrough: Self.searchHeight))
                        .presentationDragIndicator(.visible)
                        .interactiveDismissDisabled()
                    }
                }
            }
        }
        .task(id: airports.map(\.code)) {
            for airport in airports where airport.coordinate == nil {
                guard let matches = try? await AirportDirectory.shared.suggestions(for: airport.code),
                      !Task.isCancelled, let match = matches.first(where: { $0.code == airport.code }) else { continue }
                if search.origin?.code == match.code { search.origin = match }
                if search.destination?.code == match.code { search.destination = match }
            }
        }
    }

    private var map: some View {
        RouteMap(origin: search.origin, destination: search.destination)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if widthClass == .compact && panelPresented {
                    Color.clear.frame(height: panelHeight).allowsHitTesting(false)
                }
            }
    }

    private func setResultsVisible(_ visible: Bool) {
        if visible {
            detentBeforeResults = detent
            detent = .large
        } else if let previous = detentBeforeResults {
            detent = previous
            detentBeforeResults = nil
        }
    }
}
