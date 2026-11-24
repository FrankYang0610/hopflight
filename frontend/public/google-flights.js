import { $, airportLabel, api, el, flightHeading, offerCard } from "./ui.js";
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
  const airport = (code, name) => airportLabel(code, name || places[code]?.name);
  for (const [i, flight] of flights.entries()) {
    const row = el("div", null, "leg");
    const origin = airport(flight.origin, flight.origin_name);
    const destination = airport(flight.destination, flight.destination_name);
    if (i) {
      const previous = flights[i - 1];
      const transfer = el("span");
      if (previous.destination !== flight.origin) {
        transfer.append("Change airports: ", airport(previous.destination, previous.destination_name), " → ");
      } else {
        transfer.append(item.separate_at === i ? "Self-transfer at " : "Layover at ");
      }
      transfer.append(origin.cloneNode(true));
      const minutes = item.layover_minutes[i - 1];
      if (minutes != null) transfer.append(" · " + duration(minutes));
      row.append(transfer);
    }
    const heading = flightHeading(origin, destination, flight.number, flight.operating_airline || flight.airline);
    row.append(heading, el("span", flightTimes(flight, places)));
    body.append(row);
  }
  if (item.total != null) {
    const save = el("button", "Simulated checkout", "mini");
    save.onclick = () => checkout(item, route, places);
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
