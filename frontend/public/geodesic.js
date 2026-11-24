const RAD = Math.PI / 180;
export const near = (lon, ref) => lon + 360 * Math.round((ref - lon) / 360);
export function hasCoords(p) {
  return (
    p &&
    Number.isFinite(p.latitude) &&
    Math.abs(p.latitude) <= 90 &&
    Number.isFinite(p.longitude) &&
    Math.abs(p.longitude) <= 180
  );
}
function vector(p) {
  const lat = p.latitude * RAD;
  const lon = p.longitude * RAD;
  return [Math.cos(lat) * Math.cos(lon), Math.cos(lat) * Math.sin(lon), Math.sin(lat)];
}
// Interpolate each flight leg on a sphere and unwrap it across the date line.
export function arc(a, b, anchor) {
  const first = vector(a);
  const last = vector(b);
  const dot = first.reduce((n, v, i) => n + v * last[i], 0);
  const angle = Math.acos(Math.min(1, Math.max(-1, dot)));
  const sin = Math.sin(angle);
  let previous = anchor;
  return Array.from({ length: 65 }, (_, i) => {
    const t = i / 64;
    let lat, lon;
    if (Math.abs(sin) < 1e-8) {
      lat = a.latitude * (1 - t) + b.latitude * t;
      lon = a.longitude * (1 - t) + near(b.longitude, a.longitude) * t;
    } else {
      const u = Math.sin((1 - t) * angle) / sin;
      const v = Math.sin(t * angle) / sin;
      const [x, y, z] = first.map((n, k) => n * u + last[k] * v);
      lat = Math.atan2(z, Math.hypot(x, y)) / RAD;
      lon = Math.atan2(y, x) / RAD;
    }
    previous = near(lon, previous);
    return [previous, lat];
  });
}
