# HopFlight for Android

Open this directory in Android Studio and run the app on Android 7.0 or later. To build from this directory, run `./gradlew :app:assembleDebug`.

The flight planner uses Jetpack Compose. Enter two airport codes or cities, set the departure date and search preferences, then search. Each itinerary shows its fare, flights, connections and local airport times. Open its route map to pan or pinch to zoom.

The airport picker downloads the [public airport directory](https://github.com/Jonty/airline-route-data) on first lookup and searches it on the device for the rest of the app session. Selecting an airport also supplies its coordinates to the route map. Flight searches call the Hong Kong Cloud Run service over HTTPS and currently require IAM authentication. The app bundles the Leaflet map and offline land outlines. Detailed tiles come from OpenStreetMap.

Run `./gradlew :app:connectedDebugAndroidTest` with an emulator or device connected to test the search UI and itinerary details.
