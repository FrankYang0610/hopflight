# HopFlight for Android

## Run the app

Open `android/` in Android Studio and run the Jetpack Compose app on an emulator or device with Android 7.0 or later. To build a debug APK from `android/`, run `./gradlew :app:assembleDebug`.

## Airports and maps

The airport picker works offline from the first launch using the bundled `airline_routes.json` from Jonty's [airline-route-data project](https://github.com/Jonty/airline-route-data). When you select an airport, the route map shows its location.

The route map supports panning and pinch-to-zoom. The app bundles Leaflet and offline land outlines. Detailed tiles come from OpenStreetMap.

## Live flight search

Choose two airports or cities, a departure date and search preferences. Each itinerary shows the fare, flight legs, transfers and airport-local times.

The app sends its Firebase App Check token in the `X-Firebase-AppCheck` header to the Hong Kong mobile gateway. The gateway verifies the token and uses its Cloud Run Invoker permission to call the private backend.

### Firebase App Check

- **Debug.** Run the app and search Android Studio Logcat for `Firebase App Check debug token`. In the Firebase console, open **App Check → Apps**, select the Android app and register the token under **Manage debug tokens**. [Firebase debug provider guide](https://firebase.google.com/docs/app-check/android/debug-provider)
- **Release.** Register the release signing certificate's SHA-256 fingerprint in App Check and configure Play Integrity for your distribution channel. [Firebase Play Integrity guide](https://firebase.google.com/docs/app-check/android/play-integrity-provider)

## Tests

With an emulator or device connected, run `./gradlew :app:connectedDebugAndroidTest` from `android/` to test the search UI, itinerary details and route map.
