import SwiftUI

struct MapActionButton: View {
    let title: String
    let symbol: String
    let action: () -> Void

    var body: some View {
        let button = Button(action: action) { Label(title, systemImage: symbol) }
            .labelStyle(.iconOnly)
            .foregroundStyle(.primary)
            .controlSize(.large)
            .buttonBorderShape(.circle)

        if #available(iOS 26, *) {
            button.buttonStyle(.glass)
        } else {
            button.buttonStyle(.bordered)
        }
    }
}
