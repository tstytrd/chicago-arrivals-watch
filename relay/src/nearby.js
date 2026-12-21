// Nearest-stop lookup. Pure functions, no Worker APIs, so it is easy to test.

export const DEFAULTS = {
  busRadius: 400,   // meters
  busMax: 3,
  trainRadius: 800, // meters
  trainMax: 2,
};

const EARTH_RADIUS_M = 6371000;
const RAD = Math.PI / 180;

// Equirectangular approximation: well under 1 m error at these distances.
export function distanceMeters(lat1, lon1, lat2, lon2) {
  const x = (lon2 - lon1) * RAD * Math.cos(((lat1 + lat2) / 2) * RAD);
  const y = (lat2 - lat1) * RAD;
  return Math.sqrt(x * x + y * y) * EARTH_RADIUS_M;
}

// stops: [[id, name, lat, lon], ...]. Returns the closest `max` within `radius`, nearest first.
export function nearest(stops, lat, lon, radius, max) {
  // Cheap bounding-box reject before the real distance.
  const dLat = radius / (EARTH_RADIUS_M * RAD);
  const dLon = dLat / Math.max(Math.cos(lat * RAD), 0.01);
  const hits = [];
  for (const [id, name, sLat, sLon] of stops) {
    if (Math.abs(sLat - lat) > dLat || Math.abs(sLon - lon) > dLon) continue;
    const d = distanceMeters(lat, lon, sLat, sLon);
    if (d <= radius) hits.push({ id, name, dist: Math.round(d) });
  }
  hits.sort((a, b) => a.dist - b.dist || a.id - b.id);
  return hits.slice(0, max);
}

// data: { bus: [...], train: [...] } from data/stops.json.
// Returns stops for the watch, trains first, then buses, each group nearest first.
export function findNearby(data, lat, lon, opts = {}) {
  const o = { ...DEFAULTS, ...opts };
  const trains = nearest(data.train, lat, lon, o.trainRadius, o.trainMax)
    .map((s) => ({ ...s, type: "train" }));
  const buses = nearest(data.bus, lat, lon, o.busRadius, o.busMax)
    .map((s) => ({ ...s, type: "bus" }));
  return [...trains, ...buses];
}

// Parses and checks ?lat=..&lon=.. Returns {lat, lon} or {error}.
export function parseLatLon(params) {
  const rawLat = (params.get("lat") || "").trim();
  const rawLon = (params.get("lon") || "").trim();
  // Number("") is 0, so reject empty strings before converting.
  const lat = rawLat === "" ? NaN : Number(rawLat);
  const lon = rawLon === "" ? NaN : Number(rawLon);
  if (!Number.isFinite(lat) || !Number.isFinite(lon)) {
    return { error: "lat and lon are required numbers" };
  }
  if (lat < -90 || lat > 90 || lon < -180 || lon > 180) {
    return { error: "lat or lon out of range" };
  }
  return { lat, lon };
}
