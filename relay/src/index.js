// Chicago Arrivals relay: Cloudflare Worker between the watch and CTA's APIs.
//
//   GET /health                       -> {"ok":true}
//   GET /nearby?lat=..&lon=..         -> nearest stops, no arrivals
//   GET /arrivals?lat=..&lon=..       -> nearest stops with up to 3 arrivals each
//
// Secrets (set with `wrangler secret put`, never committed):
//   CTA_BUS_KEY    Bus Tracker API key
//   CTA_TRAIN_KEY  Train Tracker API key (optional: without it, stations show a note)
//   APP_TOKEN      optional; when set, requests must send header X-App-Token with this value

import stops from "../../data/stops.json" with { type: "json" };
import { findNearby, parseLatLon } from "./nearby.js";
import { fetchBus, fetchTrain } from "./cta.js";

const CACHE_MS = 25_000;       // fresh arrivals are reused this long
const ERROR_CACHE_MS = 5_000;  // failures are retried sooner

// Per-isolate memory cache: "b:1864" / "t:40380" -> { until, value: { arrivals, note? } }.
// Best effort (each Cloudflare location/isolate has its own), which is enough to
// stop a watch that refreshes repeatedly from hitting CTA every time.
const cache = new Map();

function cached(k, now) {
  const e = cache.get(k);
  return e && e.until > now ? e.value : null;
}

function remember(k, value, now) {
  if (cache.size > 2000) cache.clear();
  cache.set(k, { until: now + (value.error ? ERROR_CACHE_MS : CACHE_MS), value });
}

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

export async function arrivalsFor(nearby, env, now = Date.now()) {
  const results = new Map(); // cache key -> { arrivals, note?, error? }

  // Buses: one CTA call for every bus stop not already cached.
  const busIds = nearby.filter((s) => s.type === "bus").map((s) => s.id);
  const busMissing = busIds.filter((id) => !cached(`b:${id}`, now));
  if (busMissing.length) {
    if (!env.CTA_BUS_KEY) {
      for (const id of busMissing) results.set(`b:${id}`, { arrivals: [], note: "Bus times not set up" });
    } else {
      const r = await fetchBus(busMissing, env.CTA_BUS_KEY);
      for (const id of busMissing) {
        const value = r.arrivals[id]
          ? { arrivals: r.arrivals[id] }
          : r.error
            ? { arrivals: [], note: "Bus times unavailable", error: true }
            : { arrivals: [], note: r.notes[id] || "No arrivals" };
        remember(`b:${id}`, value, now);
        results.set(`b:${id}`, value);
      }
    }
  }

  // Trains: one CTA call per station, in parallel.
  const trainMissing = nearby.filter((s) => s.type === "train" && !cached(`t:${s.id}`, now));
  await Promise.all(trainMissing.map(async (s) => {
    let value;
    if (!env.CTA_TRAIN_KEY) {
      value = { arrivals: [], note: "Train times not set up" };
    } else {
      const r = await fetchTrain(s.id, env.CTA_TRAIN_KEY);
      value = r.error
        ? { arrivals: [], note: "Train times unavailable", error: true }
        : { arrivals: r.arrivals, ...(r.arrivals.length ? {} : { note: r.endsHere ? "No departures listed" : "No arrivals" }) };
      remember(`t:${s.id}`, value, now);
    }
    results.set(`t:${s.id}`, value);
  }));

  return nearby.map((s) => {
    const k = `${s.type === "bus" ? "b" : "t"}:${s.id}`;
    const { arrivals, note } = results.get(k) || cached(k, now) || { arrivals: [], note: "No arrivals" };
    return { ...s, arrivals, ...(note ? { note } : {}) };
  });
}

// Rate limits (bindings in wrangler.jsonc; skipped when a binding is missing, as in tests).
// RL_INSTALL: per app install, keyed by the random X-Install-Id the watch generates once.
// RL_IP: per IP address, looser, because phones on mobile networks often share one.
// Neither key is stored: the limiter only keeps short-lived counters.
export async function rateLimited(request, env) {
  const install = (request.headers.get("x-install-id") || "").slice(0, 64);
  if (install && env.RL_INSTALL) {
    const { success } = await env.RL_INSTALL.limit({ key: install });
    if (!success) return true;
  }
  const ip = request.headers.get("cf-connecting-ip") || "";
  if (ip && env.RL_IP) {
    const { success } = await env.RL_IP.limit({ key: ip });
    if (!success) return true;
  }
  return false;
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    if (request.method !== "GET") return json({ error: "method not allowed" }, 405);
    if (url.pathname === "/health") return json({ ok: true });
    if (!tokenOk(request, env)) return json({ error: "unauthorized" }, 401);
    if (await rateLimited(request, env)) {
      return json({ error: "too many requests" }, 429, { "retry-after": "60" });
    }

    if (url.pathname === "/nearby" || url.pathname === "/arrivals") {
      const p = parseLatLon(url.searchParams);
      if (p.error) return json({ error: p.error }, 400);
      const nearby = findNearby(stops, p.lat, p.lon);

      if (url.pathname === "/nearby") {
        return json({ stops: nearby }, 200, { "cache-control": "public, max-age=3600" });
      }
      return json({ stops: await arrivalsFor(nearby, env) }, 200, { "cache-control": "no-store" });
    }

    return json({ error: "not found" }, 404);
  },
};
