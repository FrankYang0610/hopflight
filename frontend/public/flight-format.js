const formatters = new Map();
const dayMs = 24 * 60 * 60 * 1000;

function airportClock(instant, timeZone) {
  if (!formatters.has(timeZone)) {
    const formatter = new Intl.DateTimeFormat("en-US", {
      timeZone,
      timeZoneName: "longOffset",
      year: "numeric",
      month: "2-digit",
      day: "2-digit",
      hour: "2-digit",
      minute: "2-digit",
      hourCycle: "h23",
    });
    formatters.set(timeZone, formatter);
  }
  const parts = Object.fromEntries(
    formatters
      .get(timeZone)
      .formatToParts(instant)
      .map((p) => [p.type, p.value]),
  );
  return {
    local: `${parts.year}-${parts.month}-${parts.day}T${parts.hour}:${parts.minute}`,
    offset: parts.timeZoneName === "GMT" ? "GMT+00:00" : parts.timeZoneName,
  };
}

function clockLabel(local, zone, offset) {
  const [date, clock] = local.split("T");
  const [year, month, day] = date.split("-");
  const zoneLabel = [zone, offset].filter(Boolean).join(" ") || "time zone unavailable";
  return `${month}/${day}/${year} ${clock.slice(0, 5)} (${zoneLabel})`;
}

export function time(utc, zone) {
  if (!utc) return "Time unavailable";
  const timeZone = zone || "UTC";
  const instant = new Date(utc);
  if (Number.isNaN(instant.getTime())) return "Time unavailable";
  try {
    const { local, offset } = airportClock(instant, timeZone);
    return clockLabel(local, timeZone, offset);
  } catch {
    return clockLabel(instant.toISOString(), "UTC", "GMT+00:00");
  }
}

export function duration(minutes) {
  const hours = Math.floor(minutes / 60);
  const remainder = minutes % 60;
  if (!hours) return remainder + "m";
  return remainder ? hours + "h " + remainder + "m" : hours + "h";
}

function localTime(value, zone) {
  if (!zone) return clockLabel(value);
  // Google Flights supplies local wall times. At a DST change each side may use a different offset.
  const local = value.slice(0, 16);
  const anchor = Date.parse(local + "Z");
  try {
    const before = airportClock(anchor - dayMs, zone).offset;
    const after = airportClock(anchor + dayMs, zone).offset;
    if (before === after) return clockLabel(local, zone, before);
    const matching = [before, after].filter((offset) => {
      const instant = Date.parse(local + offset.slice(3));
      return airportClock(instant, zone).local === local;
    });
    return clockLabel(local, zone, matching.join(" / "));
  } catch {
    return clockLabel(local, zone);
  }
}

export function flightTimes(flight, places) {
  const departure = localTime(flight.departure_local, places?.[flight.origin]?.time_zone);
  const arrival = localTime(flight.arrival_local, places?.[flight.destination]?.time_zone);
  return `${departure} → ${arrival}`;
}
