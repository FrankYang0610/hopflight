# HopFlight API

The FastAPI service searches Google Flights via SerpApi for one-way itineraries. A separate adapter exposes Duffel offers and place lookups.

## Running locally

Set `SERPAPI_API_KEY` in `backend/.env` or the environment. Run from the repository root with uv and Python 3.11 or newer.

```sh
uv venv --python 3.11 backend/.venv
uv pip install --python backend/.venv/bin/python -r backend/requirements.txt
backend/.venv/bin/python backend/run.py
```

The API listens on port 8000. Open the [interactive API reference](http://127.0.0.1:8000/docs) to try the endpoints. Use `--port` to select another port.

## Deploying to Cloud Run in Hong Kong

Run these commands from the repository root with a billing-enabled Google Cloud project. First enable the APIs and create a service account for the backend.

```sh
project_id="YOUR_PROJECT_ID"
region="asia-east2"
runtime_account="hopflight-api@${project_id}.iam.gserviceaccount.com"
gcloud services enable run.googleapis.com cloudbuild.googleapis.com artifactregistry.googleapis.com secretmanager.googleapis.com iam.googleapis.com --project "$project_id"
gcloud iam service-accounts create hopflight-api --display-name="HopFlight API" --project "$project_id"
build_account=$(gcloud builds get-default-service-account --project "$project_id" --region "$region")
gcloud projects add-iam-policy-binding "$project_id" --member="serviceAccount:${build_account##*/}" --role=roles/run.builder
```

In Secret Manager, create a secret named `hopflight-serpapi-key` with the SerpApi key as its first version. Grant the runtime account access to that secret, then deploy.

```sh
gcloud secrets add-iam-policy-binding hopflight-serpapi-key --project "$project_id" \
  --member="serviceAccount:$runtime_account" --role=roles/secretmanager.secretAccessor
gcloud run deploy hopflight-api --project "$project_id" --region "$region" --source ./backend \
  --service-account "$runtime_account" --set-secrets SERPAPI_API_KEY=hopflight-serpapi-key:1 \
  --min 0 --max 1 --cpu 1 --memory 1Gi --cpu-throttling --timeout 600 --no-allow-unauthenticated
```

Check the private service using a Google account with Cloud Run Invoker access. A healthy response includes `"status":"ok"` and `"planner_configured":true`.

```sh
service_url=$(gcloud run services describe hopflight-api --project "$project_id" --region "$region" --format='value(status.url)')
curl -fsS -H "Authorization: Bearer $(gcloud auth print-identity-token)" "$service_url/health"
```

## Mobile access to the private backend

The mobile gateway exposes `POST /api/v1/planner/routes`. It verifies the Firebase App Check token and checks the app ID against its registered mobile clients. It then uses its own Cloud Run identity to call that route. The gateway needs the Invoker role on the private backend. The SerpApi secret remains with the backend.

To deploy the gateway from the repository root, use the same Cloud project and region as the backend. Register the Android app in Firebase first and copy its app ID from Project settings. The Firebase project can be separate from the Cloud Run project.

```sh
firebase_project="YOUR_FIREBASE_PROJECT_ID"
android_app_id="YOUR_FIREBASE_ANDROID_APP_ID"
gateway_account="hopflight-mobile@${project_id}.iam.gserviceaccount.com"
backend_url=$(gcloud run services describe hopflight-api --project "$project_id" --region "$region" --format='value(status.url)')
gcloud iam service-accounts create hopflight-mobile --display-name="HopFlight mobile gateway" --project "$project_id"
gcloud run services add-iam-policy-binding hopflight-api --project "$project_id" --region "$region" \
  --member="serviceAccount:$gateway_account" --role=roles/run.invoker
gcloud run deploy hopflight-mobile --source ./gateway --project "$project_id" --region "$region" \
  --service-account "$gateway_account" --allow-unauthenticated --min 0 --max 1 \
  --cpu 1 --memory 512Mi --concurrency 8 --timeout 400 \
  --set-env-vars "FIREBASE_PROJECT_ID=$firebase_project,ANDROID_FIREBASE_APP_ID=$android_app_id,BACKEND_URL=$backend_url"
```

To enable iOS, include `IOS_FIREBASE_APP_ID` in the gateway environment when deploying this version. Use the `GOOGLE_APP_ID` from the Apple app's Firebase configuration. Both mobile apps must belong to the configured Firebase project.

A POST without the `X-Firebase-AppCheck` header should return HTTP 401. The original backend URL continues to require Cloud Run IAM authorization. [Firebase App Check verification](https://firebase.google.com/docs/app-check/custom-resource-backend) · [Cloud Run service-to-service authentication](https://docs.cloud.google.com/run/docs/authenticating/service-to-service)

## Planner endpoints

| Method | Endpoint | Purpose |
| --- | --- | --- |
| GET | `/api/v1/planner/places?query=Unalaska` | Find airport codes by city, airport name or IATA code |
| GET | `/api/v1/planner/airports?country_code=ZA&limit=25` | Browse airports, following `next_cursor` with `after` |
| POST | `/api/v1/planner/routes` | Search one-way itineraries and return flight segments, layovers and HKD quotes |
| GET | `/health` | Check service availability and provider configuration |

Example route search

```json
{
  "origin": "Hong Kong",
  "destination": "Ushuaia",
  "departure_date": "2026-12-15",
  "max_connections": 4,
  "adults": 1,
  "cabin_class": "economy"
}
```

Choose a departure date that is today or later at the origin for a live search. The planner accepts up to six connections. Exact city names expand to airports in that city. For ambiguous cities in multiple countries select a specific airport.

## Flight search

The [SerpApi Google Flights API](https://serpapi.com/google-flights-api) receives one whole-trip request for the selected date, cabin and party. We combine its best and other results, keep the cheapest quote for identical flights, and apply the selected stop limit. Each flight retains its local departure and arrival dates and times. The map follows the reported flights, including itineraries with an airport change.

If the whole-trip search succeeds but returns no eligible itinerary, the planner can try separate tickets through one gateway serving the destination. It looks up the inbound ticket and checks up to two local departure dates for the onward ticket. The flights must meet at the same airport with 90 minutes to 18 hours between tickets and satisfy the overall stop limit. This costs at most three extra searches. Provider errors and nonstop-only queries do not trigger separate-ticket searches.

At startup, the backend loads the bundled airport directory into memory for city lookups, coordinates, time zones and gateway selection. Flight dates, times and fares come from SerpApi. [Bundled airport directory](app/planner/data/airline_routes.json)

The backend, Android and iOS each bundle a copy of the same [upstream file at revision `ff16a07`](https://github.com/Jonty/airline-route-data/blob/ff16a0749fd642e469a5f561a984e77ae3740b7f/airline_routes.json). When refreshing the snapshot, replace all three copies together.

## Optional Duffel adapter

Set `DUFFEL_API_TOKEN` in the server process or in an ignored `backend/.env` file to enable the original endpoints. `backend/.env.example` documents the settings.

| Method | Endpoint | Purpose |
| --- | --- | --- |
| POST | `/api/v1/flights/search` | Normalize Duffel offers, slices and flight segments |
| GET | `/api/v1/places/suggestions?query=heathrow` | Request Duffel place suggestions |
| GET | `/api/v1/airports?country_code=US&limit=100` | Browse the Duffel airport catalogue |

A Duffel fare applies to its complete offer. Segments retain individual departure and arrival times. The response preserves the test/live mode. See the [Duffel offer request reference](https://duffel.com/docs/api/v2/offer-requests) and [split-ticket guide](https://duffel.com/docs/guides/selling-split-ticket-itineraries).

## Tests

From the repository root:

```sh
backend/.venv/bin/python -m pytest -q backend/tests
```

The tests use mocked supplier responses for flight searches, airport data and Duffel offers.
