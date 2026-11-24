import { arc, hasCoords, near } from "./geodesic.js";

const captions = {
  preview: "Endpoints · route not searched",
  live: "Dated flight itinerary",
  sandbox: "Simulated route · Duffel sandbox",
  unverified: "Reported itinerary · source mode unknown",
};

export class RouteMap {
  constructor(element) {
    this.element = element;
    this.map = L.map(element, { zoomControl: false, minZoom: 2, maxZoom: 19, zoomSnap: 1 });
    this.map.fitWorld();
    this.map.attributionControl.setPrefix(false);
    this.routes = L.layerGroup().addTo(this.map);
    this.bounds = L.latLngBounds([]);
    const pane = this.map.createPane("offlineLand");
    pane.style.zIndex = 150;
    pane.style.pointerEvents = "none";
    this.drawLand();
    L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
      maxZoom: 19,
      detectRetina: true,
      keepBuffer: 2,
      attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap contributors</a>',
    }).addTo(this.map);
    new ResizeObserver(() => this.map.invalidateSize()).observe(element);
  }

  async drawLand() {
    try {
      const response = await fetch("map/land.geojson");
      if (!response.ok) return;
      const land = await response.json();
      for (const offset of [-360, 0, 360]) {
        L.geoJSON(land, {
          pane: "offlineLand",
          interactive: false,
          coordsToLatLng: ([lon, lat]) => L.latLng(lat, lon + offset),
          style: { color: "#92aa94", weight: 0.6, fillColor: "#dde5c7", fillOpacity: 1 },
        }).addTo(this.map);
      }
    } catch {
      /* Online tiles and airport overlays can still render. */
    }
  }

  set(legs, mode) {
    this.routes.clearLayers();
    this.bounds = L.latLngBounds([]);
    const pins = new Map();
    let anchor;
    let incomplete = false;
    for (const [a, b] of legs) {
      if (hasCoords(a) && hasCoords(b)) {
        const points = arc(a, b, anchor ?? a.longitude).map(([lon, lat]) => [lat, lon]);
        if (mode !== "preview") {
          L.polyline(points, {
            color: mode === "sandbox" ? "#985b20" : "#125eaa",
            weight: 3,
            dashArray: mode === "live" ? null : "6 5",
            interactive: false,
          }).addTo(this.routes);
        }
        anchor = points.at(-1)[1];
        this.bounds.extend(points);
        pins.set(a.iata_code, points[0]);
        pins.set(b.iata_code, points.at(-1));
      } else {
        incomplete = true;
        for (const p of [a, b].filter(hasCoords)) {
          anchor = near(p.longitude, anchor ?? p.longitude);
          const point = [p.latitude, anchor];
          pins.set(p.iata_code, point);
          this.bounds.extend(point);
        }
      }
    }
    const last = legs.at(-1)?.[1]?.iata_code;
    for (const [code, point] of pins) {
      const text = document.createElement("b");
      text.textContent = code;
      L.circleMarker(point, {
        radius: 5,
        color: "#fff",
        weight: 2,
        fillColor: code === last ? "#ae5929" : "#1769a2",
        fillOpacity: 1,
      })
        .bindTooltip(text, { permanent: true, direction: "top", offset: [0, -5] })
        .addTo(this.routes);
    }
    const caption = captions[mode] + (incomplete ? " · missing coordinates" : "");
    this.element.setAttribute("aria-label", caption + " · " + [...pins.keys()].join(" to "));
    this.fit();
  }
  fit() {
    if (this.bounds.isValid()) this.map.fitBounds(this.bounds, { padding: [32, 30], maxZoom: 10, animate: false });
    else this.map.fitWorld({ animate: false });
  }
  zoomBy(levels) {
    this.map.setZoom(this.map.getZoom() + levels);
  }
}
