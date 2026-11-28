# hopflight for iOS

## Run the app

Open `ios/hopflight.xcodeproj` in Xcode, select the `hopflight` scheme and run the SwiftUI app on a simulator or iPhone with iOS 17 or later. Xcode resolves the Firebase SDK through Swift Package Manager.

## Airports and maps

Search for airports offline by name, city or IATA code from the first launch. The app bundles `airline_routes.json` from Jonty's [airline-route-data project](https://github.com/Jonty/airline-route-data).

The route map uses Apple Maps and works without any Firebase configuration.

## Live flight search

Choose two airports or cities, a departure date and search preferences. Each itinerary shows the fare, flight legs, transfers, airport-local times and the operating carrier when available.

Tap the bookmark on an itinerary to save it on your iPhone. Open **Saved trips** to see its flights and transfers offline. The date next to the fare tells you when you checked that price. Swipe left on a saved trip to delete it.

The app includes the Firebase configuration for `com.hopflight.app`. It sends its App Check token in the `X-Firebase-AppCheck` header to the Hong Kong mobile gateway. The gateway verifies the token and calls the private Cloud Run backend.

### Firebase App Check

- **Debug.** Run the app with the Xcode launch argument `-FIRDebugEnabled` and copy the App Check debug token from the Xcode console. In the Firebase console, open **App Check → Apps**, select the Apple app and register the token under **Manage debug tokens**. Run a flight search to verify the installation.
- **Release.** Select the Apple Developer team in Xcode, enable App Attest for the app identifier and register App Attest for the Apple app in Firebase. The Release configuration uses the production App Attest entitlement.

## Tests

Select the `hopflight` scheme and an iPhone simulator in Xcode, then choose **Product → Test** (⌘U) to run the itinerary unit tests and search UI tests.
