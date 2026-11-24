# HopFlight web console

The Aqua-style interface lives in `public/`. It uses Lucida Sans when available and falls back to Lucida Grande. The browser loads native JavaScript modules and a local copy of Leaflet. There is no frontend build step.

Start the web server from the repository root with Python 3.

```sh
python3 frontend/serve.py
```

The web client runs on port 4173 and forwards API requests to the [API](../backend/README.md) on port 8000. Use `--port` and `--backend-port` to change these ports.

Open [the local console](http://127.0.0.1:4173). Enter city names or airport codes, choose a departure date and select **Search flights**. Pick an airport from the suggestions to narrow a multi-airport city. Expanding a result updates the route on the map. **Fit route** restores the entire itinerary after zooming.

- Select a flight to see its times and transfers. **Separate tickets** identifies a journey assembled from individual fares. Each flight lists its local airport times. Changing the selected result updates the route map.
- **Airports** browses the online airport directory. **My trips** shows simulated bookings saved in this browser. A simulated checkout creates a local reference.
- **Google Flights** uses the SerpApi key configured on the backend.
- **Duffel API test** uses the backend's optional Duffel credentials. The console identifies sandbox offers when the provider reports test mode.

The map fetches new [OpenStreetMap](https://www.openstreetmap.org/copyright) tiles when the zoom level changes. Offline coastlines come from [Natural Earth](https://www.naturalearthdata.com/downloads/110m-physical-vectors/110m-land/). SVG route lines and airport labels redraw with the map, including across the international date line.
