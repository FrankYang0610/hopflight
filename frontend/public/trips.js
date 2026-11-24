import { $, airportLabel, el, flightHeading } from "./ui.js";
import { flightTimes, time } from "./flight-format.js";

const KEY = "hopflight.trips.v1";
function saved() {
  try {
    const list = JSON.parse(localStorage.getItem(KEY) || "[]");
    return Array.isArray(list)
      ? list.filter(
          (entry) =>
            entry?.id &&
            (Array.isArray(entry.option?.flights) || (entry.places && Array.isArray(entry.option?.tickets))),
        )
      : [];
  } catch {
    return [];
  }
}
export function checkout(option, route, places) {
  const dialog = el("dialog");
  const title = el("h2", "Simulated checkout");
  dialog.append(
    title,
    el("p", route),
    el(
      "p",
      `${option.currency} ${option.total}` +
        " · Course demonstration. Confirming saves a trip on this device. No payment or airline reservation is made.",
    ),
  );
  const confirm = el("button", "Confirm demo booking", "mini");
  const cancel = el("button", "Cancel", "mini");
  confirm.onclick = () => {
    const codes = new Set(option.flights.flatMap((f) => [f.origin, f.destination]));
    const tripPlaces = Object.fromEntries([...codes].map((code) => [code, places[code]]));
    const entry = { id: crypto.randomUUID(), route, option, places: tripPlaces };
    try {
      localStorage.setItem(KEY, JSON.stringify([entry, ...saved()]));
      dialog.replaceChildren(
        el("h2", "Demo booking saved"),
        el("p", route),
        el("p", "Reference " + entry.id.slice(0, 8).toUpperCase()),
      );
      const done = el("button", "Done", "mini");
      done.onclick = () => dialog.close();
      dialog.append(done);
    } catch {
      confirm.disabled = true;
      dialog.append(el("p", "Device storage is unavailable. The trip could not be saved."));
    }
  };
  cancel.onclick = () => dialog.close();
  dialog.append(confirm, " ", cancel);
  dialog.addEventListener("close", () => dialog.remove(), { once: true });
  document.body.append(dialog);
  dialog.showModal();
}
export function renderTrips() {
  const host = $("saved-trips");
  host.replaceChildren();
  const entries = saved();
  if (!entries.length) {
    host.append(el("p", "Complete a simulated checkout to save a dated itinerary on this device."));
    return;
  }
  for (const { id, route, option, places } of entries) {
    const details = el("details", null, "offer");
    details.append(el("summary", route + " · " + option.currency + " " + option.total));
    const body = el("div", null, "legs");
    body.append(el("strong", "Demo booking " + id.slice(0, 8).toUpperCase()));
    if (option.flights) {
      for (const f of option.flights) {
        const origin = airportLabel(f.origin, f.origin_name || places?.[f.origin]?.name);
        const destination = airportLabel(f.destination, f.destination_name || places?.[f.destination]?.name);
        const row = el("div", null, "leg");
        row.append(flightHeading(origin, destination, f.number, f.operating_airline || f.airline));
        row.append(el("span", flightTimes(f, places)));
        body.append(row);
      }
    } else {
      for (const ticket of option.tickets) {
        const departure = time(ticket.departs, places[ticket.origin]?.time_zone);
        const arrival = time(ticket.arrives, places[ticket.destination]?.time_zone);
        const origin = airportLabel(ticket.origin, places[ticket.origin]?.name);
        const destination = airportLabel(ticket.destination, places[ticket.destination]?.name);
        const row = el("p");
        row.append(origin, " → ", destination, ` · ${departure} – ${arrival}`);
        body.append(row);
      }
    }
    details.append(body);
    host.append(details);
  }
}
