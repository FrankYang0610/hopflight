# *HopFlight*: Intelligent Multi-Stop Flight Route Planner & Booking System

## Android app

Open `android/` in Android Studio and run the app on a device or emulator. Airport suggestions and the route map work without Cloud Run credentials.

The flight search API is deployed in Hong Kong. `PlannerApi.kt` already points to the active service.

```kotlin
private val base = "https://hopflight-api-411750161516.asia-east2.run.app/api/v1/planner/"
```

**Live flight searches require additional authentication setup.** For `POST /api/v1/planner/routes`, Cloud Run expects an `Authorization: Bearer <ID_TOKEN>` header from an identity with Cloud Run Invoker access (`roles/run.invoker`). The current Android client sends this request without a token and receives `403 Forbidden`. The SerpApi key stays on the backend. To verify access with an authorized Google account, use the health check in the [backend deployment guide](backend/README.md#deploying-to-cloud-run-in-hong-kong).

## Run the web app locally

Set `SERPAPI_API_KEY` in `backend/.env` or the server environment. From the repository root, install the dependencies with uv and Python 3.11 or newer, then start the API on port 8000.

```sh
uv venv --python 3.11 backend/.venv
uv pip install --python backend/.venv/bin/python -r backend/requirements.txt
backend/.venv/bin/python backend/run.py
```

In a second terminal, start the web client from the repository root.

```sh
python3 frontend/serve.py
```

Open [the flight planner](http://127.0.0.1:4173). Enter the origin, destination and departure date. The planner searches Google Flights via SerpApi for a one-way itinerary and displays each flight and layover on the map. When no itinerary is returned, it can try two separate tickets through a connecting airport. Simulated checkout saves a trip on this device.

The [backend guide](backend/README.md) covers route selection, data sources, limits and tests. The [frontend guide](frontend/README.md) covers the map, result types and standalone development.

## Original project proposal

Standard flight search engines usually prioritize direct flights or conventional connecting routes. However, flights between some cities can be very inconvenient (for example, from Hong Kong to Unalaska, Alaska), requiring two or three transfers, or even more (e.g., from Hong Kong to Los Angeles, then to Seattle, Anchorage, and finally Unalaska).

![Example multi-stop flight route from Hong Kong to Unalaska via Los Angeles, Seattle, and Anchorage](./outline_photo.png)

This project aims to develop an app that allows users to enter their departure and destination cities. The app will use publicly available civil aviation data to automatically find feasible routes through multiple airports (for example, Duffel API is a good choice), while considering the total price, flight time, and layover time of different routes (which should be neither too long nor too short).

In addition, the app may support some additional features, such as a well-designed interactive map and notifications about transit visa requirements or transfers between airports (applicable in certain countries).

Finally, the app will allow users to go through the entire flight booking process. However, since this is a course project, it will not connect to real airline APIs, so users will not be able to actually purchase tickets.

We plan to focus mainly on iOS development, using Swift with frontend frameworks such as SwiftUI and UIKit. For the backend, We're considering using Python with either Django or Flask, but we have not made a final decision yet.
