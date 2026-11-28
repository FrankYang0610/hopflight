import SwiftUI

struct TabPageLayout<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .tracking(-0.9)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("panelHeading")
                .padding(.horizontal, 20)
                .frame(minHeight: 76)
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .navigationTitle(title)
        .toolbar(.hidden, for: .navigationBar)
    }
}
