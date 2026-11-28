import SwiftUI

struct SearchView: View {
    @State private var search = FlightSearch()
    @State private var panelPresented = true
    @State private var tab: FlightTab = .find
    @State private var detent = Self.searchHeight
    @State private var previousDetent: PresentationDetent?
    @State private var coveredHeight: CGFloat = 0
    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let collapsedHeight = PresentationDetent.height(78)
    private static let searchHeight = PresentationDetent.fraction(0.55)
    private var airports: [Airport] { [search.origin, search.destination].compactMap { $0 } }

    var body: some View {
        GeometryReader { window in
            let compact = widthClass == .compact
            let dockMargin: CGFloat = 28
            let screenBottom = window.frame(in: .global).maxY + window.safeAreaInsets.bottom
            let corner = CGPoint(x: window.safeAreaInsets.leading + window.size.width - dockMargin,
                                 y: window.safeAreaInsets.top + window.size.height + window.safeAreaInsets.bottom - dockMargin)
            RouteMap(origin: search.origin, destination: search.destination, showsSavedRoutes: tab == .saved,
                     topInset: window.safeAreaInsets.top, bottomInset: coveredHeight)
            .sheet(isPresented: $panelPresented) {
                GeometryReader { sheet in
                    let placement = compact
                        ? SearchActionPlacement(corner: corner, width: window.size.width - 2 * dockMargin, in: sheet)
                        : SearchActionPlacement()
                    SearchPanel(search: $search, collapsed: sheet.size.height < 150,
                                actionPlacement: placement, setExpanded: setPanelExpanded, tab: $tab)
                }
                .ignoresSafeArea(.container, edges: compact && previousDetent == nil ? .bottom : [])
                .onGeometryChange(for: CGFloat.self) { sheet in
                    // A second sheet can move the bottom panel during airport selection.
                    compact ? sheet.size.height : max(0, screenBottom - sheet.frame(in: .global).minY)
                } action: { height in
                    if detent != .large { coveredHeight = height }
                }
                .presentationDetents([Self.collapsedHeight, Self.searchHeight, .large], selection: $detent)
                .presentationBackground(Color(uiColor: .systemBackground))
                .presentationBackgroundInteraction(compact ? .enabled(upThrough: Self.searchHeight) : .enabled)
                .presentationDragIndicator(.visible)
                .interactiveDismissDisabled()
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

    private func setPanelExpanded(_ visible: Bool, tab: FlightTab) {
        withAnimation(reduceMotion ? nil : .default) {
            if visible {
                previousDetent = detent
                detent = .large
            } else if let previous = previousDetent {
                detent = tab == .saved ? Self.searchHeight : previous
                previousDetent = nil
            }
        }
    }
}
