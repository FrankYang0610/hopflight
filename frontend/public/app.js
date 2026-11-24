import { RouteMap } from "./map.js";
import { $, api, el, notice } from "./ui.js";
import { renderOffers } from "./duffel-view.js";
import { initDirectory } from "./directory.js";
import { initInputs } from "./airport-inputs.js";
import { runPlanner } from "./google-flights.js";
import { renderTrips } from "./trips.js";
const selected = { from: null, to: null };
const places = new Map();
const map = new RouteMap($("map"));
const fields = ["from", "to"];
function name(p) {
  return p?.city_name || p?.name || p?.iata_code || "";
}
function remember(p) {
  if (p?.iata_code) {
    const old = places.get(p.iata_code);
    places.set(p.iata_code, { ...old, ...Object.fromEntries(Object.entries(p).filter(([, v]) => v != null)) });
  }
  return p;
}
function locate(p) {
  if (!p) return null;
  const known = places.get(p.iata_code);
  return { ...p, latitude: p.latitude ?? known?.latitude, longitude: p.longitude ?? known?.longitude };
}
function setPlace(side, p, typedName = "") {
  selected[side] = p;
  remember(p);
  $(side).value = name(p) || typedName;
  $(side + "-code").textContent = p?.iata_code || "";
}
function rawPlace(side) {
  const code = $(side).value.trim().toUpperCase();
  return selected[side] || (/^[A-Z]{3}$/.test(code) ? places.get(code) || { iata_code: code } : null);
}
for (let n = 1; n <= 9; n++) $("guests").add(new Option(String(n), String(n)));

let activeSearch;
let currentTab = "flight";
const statusText = { airport: "Ready", trips: "Saved on this device" };
function setStatus(tab, text) {
  statusText[tab] = text;
  if (currentTab === tab) $("status").textContent = text;
}
function setSearching(searching) {
  $("search").disabled = searching;
  $("search").querySelector("span").textContent = searching ? "Searching…" : "Search flights";
}
function showHeading(a, b) {
  $("route-heading").replaceChildren(
    document.createTextNode(name(a) || $("from").value.trim() || "Origin"),
    el("span", " → "),
    document.createTextNode(name(b) || $("to").value.trim() || "Destination"),
  );
}
function resetSearch(origin, destination) {
  activeSearch?.abort();
  activeSearch = null;
  map.set(origin || destination ? [[origin, destination]] : [], "preview");
  $("flight-results").hidden = true;
  $("results").replaceChildren();
  $("offer-count").textContent = "";
}
function preview() {
  for (const side of fields) $(side).setCustomValidity("");
  const a = rawPlace("from");
  const b = rawPlace("to");
  resetSearch(a, b);
  setSearching(false);
  const parts = new Intl.DateTimeFormat("en-US", {
    timeZone: a?.time_zone || "Etc/GMT+12",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).formatToParts(new Date());
  const localDate = Object.fromEntries(parts.map(({ type, value }) => [type, value]));
  $("departure").min = [localDate.year, localDate.month, localDate.day].join("-");
  showHeading(a, b);
}
const closeInputs = initInputs({ fields, selected, setPlace, preview, name });
$("swap").onclick = () => {
  closeInputs();
  const a = rawPlace("from");
  const b = rawPlace("to");
  const fromText = $("from").value;
  const toText = $("to").value;
  setPlace("from", b, toText);
  setPlace("to", a, fromText);
  preview();
};
for (const id of ["departure", "guests", "cabin", "stops"]) $(id).addEventListener("change", preview);
$("source").addEventListener("change", () => {
  closeInputs();
  health();
  const max = $("source").value === "duffel" ? 4 : 6;
  for (const option of $("stops").options) option.disabled = Number(option.value) > max;
  if (Number($("stops").value) > max) $("stops").value = String(max);
  preview();
});
$("fit").onclick = () => map.fit();
$("zoom-in").onclick = () => map.zoomBy(1);
$("zoom-out").onclick = () => map.zoomBy(-1);
$("flight-form").addEventListener("submit", async (e) => {
  e.preventDefault();
  closeInputs();
  const a = rawPlace("from");
  const b = rawPlace("to");
  const planner = $("source").value === "planner";
  const origin = a?.iata_code || (planner && $("from").value.trim());
  const destination = b?.iata_code || (planner && $("to").value.trim());
  if (!origin || !destination || origin.toLowerCase() === destination.toLowerCase()) {
    const target = !origin ? $("from") : $("to");
    target.setCustomValidity(
      !origin || !destination ? "Select a place or enter a three-letter IATA code." : "Choose two different airports.",
    );
    target.reportValidity();
    return;
  }
  resetSearch(a, b);
  const controller = new AbortController();
  activeSearch = controller;
  setSearching(true);
  const query = {
    origin,
    destination,
    departure_date: $("departure").value,
    cabin_class: $("cabin").value,
    max_connections: Number($("stops").value),
  };
  const adults = Number($("guests").value);
  try {
    if (planner) {
      await runPlanner({ ...query, adults }, map, controller.signal);
    } else {
      const passengers = Array.from({ length: adults }, () => ({ type: "adult" }));
      const data = await api("/api/v1/flights/search", {
        method: "POST",
        signal: controller.signal,
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ ...query, passengers }),
      });
      if (!controller.signal.aborted) renderOffers(data, map, locate);
    }
  } catch (error) {
    if (!controller.signal.aborted) {
      $("flight-results").hidden = false;
      $("results").append(el("p", error.message, "planner-state"));
    }
  } finally {
    if (activeSearch === controller) {
      activeSearch = null;
      setSearching(false);
    }
  }
});
function tab(which) {
  currentTab = which;
  for (const id of ["flight", "airport", "trips"]) {
    $(id + "-panel").hidden = id !== which;
    if (id === which) $(id + "-tab").setAttribute("aria-current", "page");
    else $(id + "-tab").removeAttribute("aria-current");
  }
  $("status").hidden = which === "flight";
  $("status").textContent = statusText[which] || "";
  if (which === "trips") renderTrips();
}
$("flight-tab").onclick = () => tab("flight");
$("airport-tab").onclick = () => tab("airport");
$("trips-tab").onclick = () => tab("trips");
initDirectory(remember, setStatus);
async function health() {
  let detail;
  let ok = false;
  try {
    const r = await api("/health");
    ok = r.status === "ok" && ($("source").value === "duffel" ? r.provider_configured : r.planner_configured);
    detail = [
      "Google Flights via SerpApi: " + (r.planner_configured ? "configured." : "API key required."),
      "Duffel: " + (r.provider_configured ? "configured." : "token required."),
    ].join(" ");
  } catch (error) {
    detail = error.message;
  }
  $("health-label").textContent = ok ? "Online" : "Check connection";
  $("health-detail").textContent = detail;
  $("health-open").querySelector(".lamp").className = "lamp " + (ok ? "ok" : "warn");
}
$("health-open").onclick = () => {
  $("health-dialog").showModal();
  health();
};
$("health-close").onclick = () => $("health-dialog").close();
$("health-refresh").onclick = health;
notice($("airports"), "Browse airports", "Enter a country code or load the worldwide directory.", "tower");
preview();
health();
