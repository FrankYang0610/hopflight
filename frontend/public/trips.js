import { $, el } from "./ui.js";
import { time, flightTimes } from "./flight-format.js";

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
export function checkout(option, route) {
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
    const entry = { id: crypto.randomUUID(), route, option };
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
      for (const f of option.flights) body.append(el("p", f.origin + " → " + f.destination + " · " + flightTimes(f)));
    } else {
      for (const ticket of option.tickets) {
        const departure = time(ticket.departs, places[ticket.origin]?.time_zone);
        const arrival = time(ticket.arrives, places[ticket.destination]?.time_zone);
        body.append(el("p", `${ticket.origin} → ${ticket.destination} · ${departure} – ${arrival}`));
      }
    }
    details.append(body);
    host.append(details);
  }
}
