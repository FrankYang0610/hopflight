# HopFlight for Android

Open this directory in Android Studio and run the app on Android 7.0 or later. To build from this directory, run `./gradlew :app:assembleDebug`.

The flight planner uses Jetpack Compose. Enter two airport codes or cities, set the departure date and search preferences, then search. Each itinerary shows its fare, flights, connections and local airport times. Open its route map to pan or pinch to zoom.

The airport picker downloads the [public airport directory](https://github.com/Jonty/airline-route-data) on first lookup and searches it on the device for the rest of the app session. Selecting an airport also supplies its coordinates to the route map. The app bundles the Leaflet map and offline land outlines. Detailed tiles come from OpenStreetMap.

Run `./gradlew :app:connectedDebugAndroidTest` with an emulator or device connected to test the search UI and itinerary details.

## Firebase App Check

For a debug installation, run the app and search Android Studio Logcat for `Firebase App Check debug token`. In the Firebase console, open **Security → App Check → Apps → HopFlight → ⋮ → Manage debug tokens** and register that installation’s debug token. [Firebase debug provider guide](https://firebase.google.com/docs/app-check/android/debug-provider)

Release builds use Play Integrity. Register the release signing certificate’s SHA-256 fingerprint in the App Check settings and configure the provider for your distribution channel. [Firebase Play Integrity guide](https://firebase.google.com/docs/app-check/android/play-integrity-provider)

Flight searches send the token in the `X-Firebase-AppCheck` header to the Hong Kong mobile gateway. The gateway verifies the app and uses its Cloud Run Invoker permission to call the private backend. [Deployment details](../backend/README.md#android-access-to-the-private-backend)
