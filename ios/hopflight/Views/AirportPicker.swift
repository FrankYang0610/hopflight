import SwiftUI

enum Endpoint: String, Identifiable {
    case from = "From", to = "To"
    var id: Self { self }
}

struct AirportPicker: View {
    let endpoint: Endpoint
    let select: (Airport) -> Void
    @Environment(\.dismiss) private var dismiss
    @ScaledMetric(relativeTo: .title3) private var codeColumnWidth = 52.0
    @State private var query = ""
    @State private var lookup = Lookup.idle
    @State private var searchActive = false

    private enum Lookup {
        case idle, searching, matches([Airport]), unavailable
    }

    private var term: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var code: String? {
        let upper = term.uppercased()
        return upper.range(of: "^[A-Z]{3}$", options: .regularExpression) == nil ? nil : upper
    }

    var body: some View {
        NavigationStack {
            ZStack {
                switch lookup {
                case .idle:
                    Color.clear
                case .searching:
                    ProgressView().progressViewStyle(.circular).accessibilityLabel("Searching airports")
                case .matches(let airports):
                    if airports.isEmpty && code == nil {
                        Text("No matching airports.").foregroundStyle(.secondary)
                    } else {
                        resultsList(airports)
                    }
                case .unavailable:
                    VStack(spacing: 12) {
                        Text("Airport suggestions are unavailable. You can enter a three-letter code.").foregroundStyle(.secondary)
                        if let code { useCodeButton(code) }
                    }.multilineTextAlignment(.center).padding(.horizontal, 28)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle(endpoint == .from ? "Flying from" : "Flying to")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .searchable(text: $query, isPresented: $searchActive, placement: .navigationBarDrawer(displayMode: .always), prompt: "City or airport code")
            .autocorrectionDisabled().textInputAutocapitalization(.never)
            .onAppear { searchActive = true }
            .task(id: term) { await search(for: term) }
        }.presentationDragIndicator(.visible)
    }

    private func resultsList(_ airports: [Airport]) -> some View {
        List {
            ForEach(airports) { airport in
                Button { choose(airport) } label: {
                    HStack(spacing: 12) {
                        Text(airport.code).font(.title3.weight(.bold)).fontWidth(.condensed)
                            .frame(minWidth: codeColumnWidth)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(airport.name.isEmpty ? airport.code : airport.name).font(.body.weight(.medium))
                            if !airport.city.isEmpty { Text(airport.city).font(.subheadline).foregroundStyle(.secondary) }
                        }
                    }
                    .foregroundStyle(.primary).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }
                .listRowInsets(EdgeInsets(top: 12, leading: 24, bottom: 12, trailing: 20))
                .accessibilityIdentifier("airport-\(airport.code)")
            }
            if let code, !airports.contains(where: { $0.code == code }) { useCodeButton(code) }
        }
        .listStyle(.plain).scrollDismissesKeyboard(.interactively)
    }

    private func useCodeButton(_ code: String) -> some View {
        Button("Use airport code \(code)") { choose(Airport(code: code)) }.accessibilityIdentifier("airport-\(code)")
    }

    private func search(for term: String) async {
        guard term.count >= 2 else { lookup = .idle; return }
        lookup = .searching
        do {
            try await Task.sleep(for: .milliseconds(250))
            let airports = try await AirportDirectory.shared.suggestions(for: term)
            try Task.checkCancellation()
            lookup = .matches(airports)
        } catch {
            if !Task.isCancelled { lookup = .unavailable }
        }
    }

    private func choose(_ airport: Airport) { select(airport); dismiss() }
}
