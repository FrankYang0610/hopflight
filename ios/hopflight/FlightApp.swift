import SwiftUI
import SwiftData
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
            .modelContainer(for: SavedTrip.self)
    }
}

extension Color {
    static let flightBlue = Color(uiColor: .systemBlue)
    static let flightSurface = Color(uiColor: .secondarySystemBackground)
}
