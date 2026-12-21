// cta-garmin relay: Cloudflare Worker between the watch and CTA's APIs.
//
// Milestone 2: GET /nearby?lat=..&lon=..  -> nearest stops, no arrivals yet.
// Milestone 3 adds GET /arrivals with live CTA predictions.
//
// Secrets (set with `wrangler secret put`, never committed):
//   APP_TOKEN  optional; when set, requests must send header X-App-Token with this value.

import stops from "../../data/stops.json" with { type: "json" };
import { findNearby, parseLatLon } from "./nearby.js";

function json(body, status = 200, extraHeaders = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json; charset=utf-8", ...extraHeaders },
  });
}

function tokenOk(request, env) {
  if (!env.APP_TOKEN) return true;
  const sent = request.headers.get("x-app-token") || "";
  // Length check + XOR compare so timing doesn't leak how much matched.
  if (sent.length !== env.APP_TOKEN.length) return false;
  let diff = 0;
  for (let i = 0; i < sent.length; i++) diff |= sent.charCodeAt(i) ^ env.APP_TOKEN.charCodeAt(i);
  return diff === 0;
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    if (request.method !== "GET") return json({ error: "method not allowed" }, 405);
    if (url.pathname === "/health") return json({ ok: true });
    if (!tokenOk(request, env)) return json({ error: "unauthorized" }, 401);

    if (url.pathname === "/nearby") {
      const p = parseLatLon(url.searchParams);
      if (p.error) return json({ error: p.error }, 400);
      return json({ stops: findNearby(stops, p.lat, p.lon) }, 200, {
        "cache-control": "public, max-age=3600",
      });
    }

    return json({ error: "not found" }, 404);
  },
};
