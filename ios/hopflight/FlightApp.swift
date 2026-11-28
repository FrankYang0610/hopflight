import SwiftUI
import FirebaseCore
import FirebaseAppCheck

@main
struct FlightApp: App {
    init() {
        if Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist") != nil {
            #if DEBUG
            AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())
            #else
            AppCheck.setAppCheckProviderFactory(AppAttestProviderFactory())
            #endif
            FirebaseApp.configure()
        }
    }

    var body: some Scene {
        WindowGroup { SearchView().tint(.flightBlue) }
    }
}

extension Color {
    static let flightBlue = Color(uiColor: .systemBlue)
    static let flightSurface = Color(uiColor: .secondarySystemBackground)
}
