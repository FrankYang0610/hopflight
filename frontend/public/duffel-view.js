import { $, airportLabel, el, flightHeading, notice, offerCard } from "./ui.js";
import { time } from "./flight-format.js";
export function renderOffers(data, map, locate) {
  const offers = data.offers;
  const n = offers.length;
  $("flight-results").hidden = false;
  $("offer-count").textContent = n || "";
  if (!n) {
    notice(
      $("results"),
      "No offers returned",
      "Duffel returned no itineraries for this search. Try another date or increase the maximum stops.",
    );
    return;
  }
  const group = el("div");
  // Every offer in one Duffel request belongs to the same environment.
  // Older backend responses omit live_mode. Duffel Airways only exists in test mode.
  const sandbox =
    data.live_mode === false ||
    offers.some((offer) => offer.live_mode === false || offer.owner_name === "Duffel Airways");
  const live = data.live_mode === true || offers.every((offer) => offer.live_mode === true);
  const mode = sandbox ? "sandbox" : live ? "live" : "unverified";
  const results = $("results");
  results.replaceChildren();
  if (sandbox) {
    $("offer-count").textContent = n + (n === 1 ? " test offer" : " test offers");
    results.append(el("p", "Duffel sandbox · Routes, times and fares are simulated.", "source-note"));
  } else if (!live) {
    results.append(el("p", "Source mode unknown · Check the airline schedule to confirm service.", "source-note"));
  }
  for (const [i, offer] of offers.entries()) {
    const segments = offer.slices.flatMap((slice) => slice.segments);
    const path = segments.length
      ? [segments[0].origin.iata_code, ...segments.map((s) => s.destination.iata_code)].join(" → ")
      : "Itinerary";
    const segmentLabel = sandbox ? "simulated segment" : "segment";
    const countLabel = segments.length ? segments.length + " " + segmentLabel + (segments.length === 1 ? "" : "s") : "";
    const meta = document.createDocumentFragment();
    if (offer.owner_name) meta.append(el("strong", offer.owner_name));
    if (offer.owner_name && countLabel) meta.append(" · ");
    meta.append(countLabel);
    const details = el("div", null, "legs");
    for (const s of segments) {
      const row = el("div", null, "leg");
      const flight = s.marketing_flight_number || s.operating_flight_number;
      const origin = airportLabel(s.origin.iata_code, s.origin.name);
      const destination = airportLabel(s.destination.iata_code, s.destination.name);
      row.append(
        flightHeading(origin, destination, flight, s.operating_carrier?.name),
        el("span", time(s.departure_time, s.origin.time_zone) + " → " + time(s.arrival_time, s.destination.time_zone)),
      );
      details.append(row);
    }
    if (!segments.length) details.append(el("p", "No segment details returned."));
    const card = offerCard(path, meta, offer.total_currency + " " + offer.total_amount, details);
    card.open = i === 0;
    group.append(card);
    card.addEventListener("toggle", () => {
      if (card.open && card.isConnected) {
        const legs = segments.map((segment) => [locate(segment.origin), locate(segment.destination)]);
        map.set(legs, mode);
      }
    });
  }
  results.append(group);
}
