export const $ = (id) => document.getElementById(id);
const icons = {
  plane: "M3 13l7-2 7-8c1-1 3 0 2 2l-5 8 5 5-2 1-6-4-4 4-1 2-1-4-4-2z",
  tower: "M4 4h16l-3 6H7z M7 7h10 M10 10v9m4-9v9 M6 20h12",
  search: "M16 16l5 5 M18 10a8 8 0 1 1-16 0 8 8 0 0 1 16 0z",
  swap: "M7 20V4m-4 4 4-4 4 4 M17 4v16m-4-4 4 4 4-4",
  globe: "M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0z M2 12h20 M12 2c-6 5-6 15 0 20 6-5 6-15 0-20z",
  fit: "M3 9V4h5m8 0h5v5M3 15v5h5m8 0h5v-5 M15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0z",
  list: "M8 5h13M8 12h13M8 19h13 M3 5h1m-1 7h1m-1 7h1",
  alert: "M12 3 2 21h20z M12 9v5m0 3v.5",
};
function icon(name) {
  const host = document.createElement("i");
  host.dataset.icon = name;
  decorate(host);
  return host;
}
function decorate(host) {
  const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
  svg.setAttribute("viewBox", "0 0 24 24");
  svg.setAttribute("aria-hidden", "true");
  const path = document.createElementNS(svg.namespaceURI, "path");
  path.setAttribute("d", icons[host.dataset.icon]);
  svg.append(path);
  host.append(svg);
}
document.querySelectorAll("[data-icon]").forEach(decorate);
export function el(tag, text, cls) {
  const node = document.createElement(tag);
  if (text != null) node.textContent = text;
  if (cls) node.className = cls;
  return node;
}
export function airportLabel(code, name) {
  const label = el("span");
  label.append(el("strong", code));
  if (name && name !== code) label.append(` (${name})`);
  return label;
}
export function flightHeading(origin, destination, number, operator) {
  const heading = el("div", null, "leg-heading");
  heading.append(origin, " → ", destination);
  if (number) heading.append(" · ", el("strong", number));
  if (operator) heading.append(" · Operated by ", el("strong", operator));
  return heading;
}
export function offerCard(title, meta, price, body) {
  const card = el("details", null, "offer");
  card.name = "flight-offers";
  const summary = el("summary");
  const description = el("span", null, "meta");
  description.append(meta);
  summary.append(el("strong", title), description, el("b", price));
  card.append(summary, body);
  return card;
}
export function notice(target, title, body, symbol = "plane", bad = false) {
  const row = el("div", null, "notice" + (bad ? " bad" : ""));
  const mark = el("span", null, "notice-icon");
  mark.append(icon(symbol));
  const copy = el("div");
  copy.append(el("strong", title), document.createTextNode(body));
  row.append(mark, copy);
  target.replaceChildren(row);
}
export async function api(path, options) {
  const r = await fetch(path, { cache: "no-store", ...options });
  let data;
  try {
    data = await r.json();
  } catch {
    throw new Error("The local server returned an unreadable response.");
  }
  if (!r.ok) {
    const d = data?.detail;
    const message = typeof d === "string" ? d : Array.isArray(d) ? d.map((v) => v.msg).join(" ") : d?.message;
    throw new Error(message || `Request failed (HTTP ${r.status}).`);
  }
  return data;
}
