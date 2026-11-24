export function time(utc, zone) {
  if (!utc) return "Time unavailable";
  const options = { month: "short", day: "numeric", hour: "2-digit", minute: "2-digit", timeZoneName: "short" };
  try {
    return new Intl.DateTimeFormat("en-GB", { ...options, timeZone: zone || "UTC" }).format(new Date(utc));
  } catch {
    return utc;
  }
}

export function duration(minutes) {
  const hours = Math.floor(minutes / 60);
  const remainder = minutes % 60;
  if (!hours) return remainder + "m";
  return remainder ? hours + "h " + remainder + "m" : hours + "h";
}

export function flightTimes(flight) {
  const local = (value) => value.slice(0, 16).replace("T", " ");
  return local(flight.departure_local) + " → " + local(flight.arrival_local);
}
