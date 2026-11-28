import SwiftUI

struct SearchOptions: View {
    @Binding var search: FlightSearch

    var body: some View {
        Form {
            Picker("Travelers", selection: $search.adults) {
                ForEach(1...9, id: \.self) { n in Text(n == 1 ? "1 adult" : "\(n) adults").tag(n) }
            }
            Picker("Cabin", selection: $search.cabin) {
                ForEach(Cabin.allCases, id: \.self) { Text($0.title).tag($0) }
            }.accessibilityIdentifier("Cabin")
            Picker("Max. stops", selection: $search.maxStops) {
                ForEach(0...6, id: \.self) { n in
                    Text(n == 0 ? "Nonstop" : n == 1 ? "1 stop" : "\(n) stops").tag(n)
                }
            }
        }
        .pickerStyle(.menu).scrollContentBackground(.hidden).scrollBounceBehavior(.basedOnSize)
    }
}
