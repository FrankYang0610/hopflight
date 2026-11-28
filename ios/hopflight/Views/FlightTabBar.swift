import SwiftUI

enum FlightTab: Int, Hashable {
    case find, saved
}

struct FlightTabBar: View {
    @Binding var selection: FlightTab
    let submit: () -> Void

    var body: some View {
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: 0) { row }
        } else {
            row
        }
    }

    // Both capsules use the same row height, set by the icons and the current text size.
    private var row: some View {
        HStack(spacing: 7) {
            tabs
            if selection == .find { continueButton }
            else { continueButton.hidden() }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var tabs: some View {
        ZStack {
            TripSelector(selection: $selection)
            HStack(spacing: 0) {
                label(.find, title: "Find flights", symbol: "airplane")
                label(.saved, title: "Saved trips", symbol: selection == .saved ? "bookmark.fill" : "bookmark")
            }
            .padding(4)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .modifier(TabGlass())
    }

    private func label(_ tab: FlightTab, title: String, symbol: String) -> some View {
        VStack(spacing: 2) {
            Image(systemName: symbol).font(.title3.weight(.semibold))
            Text(title).font(.caption.weight(.medium)).multilineTextAlignment(.center)
        }
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(selection == tab ? Color.flightBlue : .primary)
    }

    private var continueButton: some View {
        let label = HStack(spacing: 5) {
            Text("Continue")
            Image(systemName: "arrow.forward").accessibilityHidden(true)
        }.font(.headline)
        return label.padding(.horizontal).frame(maxHeight: .infinity).hidden().overlay {
            let button = Button(action: submit) {
                label.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if #available(iOS 26, *) {
                button.buttonStyle(.glassProminent).buttonBorderShape(.capsule).tint(.flightBlue)
            } else {
                button.buttonStyle(.borderedProminent).buttonBorderShape(.capsule).tint(.flightBlue)
            }
        }
    }
}

// UIKit tracks the finger and renders the moving selection. SwiftUI supplies the
// two-line labels; the native segments keep their titles for VoiceOver.
private struct TripSelector: UIViewRepresentable {
    @Binding var selection: FlightTab

    func makeUIView(context: Context) -> UISegmentedControl {
        let control = UISegmentedControl(items: ["Find flights", "Saved trips"])
        for state: UIControl.State in [.normal, .selected, .highlighted] {
            control.setTitleTextAttributes([.foregroundColor: UIColor.clear], for: state)
        }
        control.accessibilityIdentifier = "flightTabs"
        control.addAction(UIAction { [weak control] _ in
            guard let control, let tab = FlightTab(rawValue: control.selectedSegmentIndex) else { return }
            selection = tab
        }, for: .valueChanged)
        return control
    }

    func updateUIView(_ control: UISegmentedControl, context: Context) {
        if control.selectedSegmentIndex != selection.rawValue {
            control.selectedSegmentIndex = selection.rawValue
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UISegmentedControl, context: Context) -> CGSize? {
        guard let width = proposal.width, let height = proposal.height else { return nil }
        return CGSize(width: width, height: height)
    }
}

private struct TabGlass: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.glassEffect(.regular, in: .capsule)
        } else {
            content.background(.regularMaterial, in: Capsule())
        }
    }
}
