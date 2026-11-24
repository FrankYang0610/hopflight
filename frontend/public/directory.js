import { $, api, el, notice } from "./ui.js";
export function initDirectory(remember, setStatus) {
  let airportRequest;
  let cursor = null;
  let airportRows = [];
  let query;
  function showAirports() {
    if (!airportRows.length) {
      notice($("airports"), "No airports returned", "Try another country code or leave it blank.", "tower");
      return;
    }
    const table = el("table");
    const head = table.createTHead().insertRow();
    for (const col of ["IATA", "Airport", "City", "Country"]) head.append(el("th", col));
    const body = table.createTBody();
    for (const p of airportRows) {
      const row = body.insertRow();
      for (const value of [p.iata_code, p.name, p.city_name, p.country_code])
        row.insertCell().textContent = value || "—";
    }
    $("airports").replaceChildren(table);
  }
  async function loadAirports(more = false) {
    airportRequest?.abort();
    const controller = new AbortController();
    airportRequest = controller;
    if (!more) {
      airportRows = [];
      cursor = null;
      query = new URLSearchParams({ limit: $("limit").value });
      const country = $("country").value.trim().toUpperCase();
      if (country) query.set("country_code", country);
      notice($("airports"), "Loading airports…", "Reading the global airport directory.", "tower");
    }
    $("more").hidden = true;
    setStatus("airport", "Loading airports…");
    if (more) query.set("after", cursor);
    try {
      const data = await api("/api/v1/planner/airports?" + query, { signal: controller.signal });
      if (controller.signal.aborted) return;
      airportRows.push(...data.airports.map(remember));
      cursor = data.next_cursor;
      showAirports();
      $("more").hidden = !cursor;
      setStatus("airport", airportRows.length + " airport" + (airportRows.length === 1 ? "" : "s") + " loaded");
    } catch (error) {
      if (controller.signal.aborted) return;
      if (!more) notice($("airports"), "Airport lookup failed", error.message, "alert", true);
      $("more").hidden = !cursor;
      setStatus("airport", error.message);
    }
  }
  $("airport-form").onsubmit = (e) => {
    e.preventDefault();
    loadAirports();
  };
  $("more").onclick = () => loadAirports(true);
}
