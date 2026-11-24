import { $, api, el, offerCard } from "./ui.js";
import { duration, flightTimes } from "./flight-format.js";
import { checkout } from "./trips.js";

function routeTitle(flights) {
  let title = flights[0].origin;
  for (const [i, flight] of flights.entries()) {
    if (i && flights[i - 1].destination !== flight.origin) title += " ⇢ " + flight.origin;
    title += " → " + flight.destination;
  }
  return title;
}

function flightCard(item, places, map) {
  const { flights } = item;
  const route = routeTitle(flights);
  const price = item.total == null ? "Price unavailable" : item.currency + " " + item.total.toLocaleString("en-US");
  const stops = flights.length - 1;
  const meta = [stops ? stops + (stops === 1 ? " stop" : " stops") : "Nonstop", duration(item.elapsed_minutes)];
  if (item.separate_at != null) meta.push("Separate tickets");

  const body = el("div", null, "legs");
  for (const [i, flight] of flights.entries()) {
    const row = el("div", null, "leg");
    if (i) {
      const arrival = flights[i - 1].destination;
      let label =
        arrival !== flight.origin
          ? "Change airports: " + arrival + " → " + flight.origin
          : (item.separate_at === i ? "Self-transfer at " : "Layover at ") + arrival;
      const minutes = item.layover_minutes[i - 1];
      if (minutes != null) label += " · " + duration(minutes);
      row.append(el("span", label));
    }
    const label = [flight.origin + " → " + flight.destination, flight.number, flight.airline]
      .filter(Boolean)
      .join(" · ");
    row.append(el("strong", label), el("span", flightTimes(flight)));
    body.append(row);
  }
  if (item.total != null) {
    const save = el("button", "Simulated checkout", "mini");
    save.onclick = () => checkout(item, route);
    body.append(save);
  }
  const card = offerCard(route, meta.join(" · "), price, body);
  card.addEventListener("toggle", () => {
    if (card.open && card.isConnected) {
      const legs = flights.map((flight) => [places[flight.origin], places[flight.destination]]);
      map.set(legs, "live");
    }
  });
  return card;
}

export async function runPlanner(query, map, signal) {
  const { itineraries, places } = await api("/api/v1/planner/routes", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(query),
    signal,
  });
  if (signal.aborted) return;
  const cards = itineraries.map((item) => flightCard(item, places, map));
  if (cards.length) cards[0].open = true;
  else cards.push(el("p", "No matching flights. Try another date or stop limit.", "planner-state"));
  $("results").replaceChildren(...cards);
  $("offer-count").textContent = itineraries.length || "";
  $("flight-results").hidden = false;
}
