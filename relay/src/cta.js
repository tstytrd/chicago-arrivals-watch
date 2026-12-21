// CTA Bus Tracker and Train Tracker clients.
// The parse* functions are pure (no network) so they can be unit-tested with sample responses.
//
// Each arrival sent to the watch:
//   { route: "66" | "Blue", dest: "Navy Pier", min: 4, dir?: "E", dly?: true, sch?: true }
// min 0 means due / approaching. `sch` marks a schedule-based (not GPS-tracked) train time.

export const BUS_URL = "https://www.ctabustracker.com/bustime/api/v3/getpredictions";
export const TRAIN_URL = "https://lapi.transitchicago.com/api/1.0/ttarrivals.aspx";
export const MAX_ARRIVALS = 3;
const TIMEOUT_MS = 5000;

const TRAIN_LINES = {
  Red: "Red", Blue: "Blue", Brn: "Brown", G: "Green",
  Org: "Orange", P: "Purple", Pink: "Pink", Y: "Yellow",
};

// "20261221 14:05" or "20261221 14:05:30" (Chicago local time) -> ms on a fake UTC clock.
// Only differences between two such values are used, so the time zone cancels out.
export function parseBusTime(s) {
  const m = /^(\d{4})(\d{2})(\d{2}) (\d{2}):(\d{2})(?::(\d{2}))?$/.exec(s || "");
  if (!m) return NaN;
  return Date.UTC(+m[1], +m[2] - 1, +m[3], +m[4], +m[5], +(m[6] || 0));
}

// "2026-12-21T14:05:30" (Chicago local time) -> ms on the same fake UTC clock.
export function parseTrainTime(s) {
  const m = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})$/.exec(s || "");
  if (!m) return NaN;
  return Date.UTC(+m[1], +m[2] - 1, +m[3], +m[4], +m[5], +m[6]);
}

function byMinutes(a, b) {
  return a.min - b.min;
}

// Bus Tracker getpredictions JSON -> { arrivals: { stpid: [...] }, notes: { stpid: "..." }, error? }
export function parseBus(body) {
  const r = body && body["bustime-response"];
  const out = { arrivals: {}, notes: {} };
  if (!r) return { ...out, error: "bad bus response" };

  for (const p of r.prd || []) {
    const id = Number(p.stpid);
    let min;
    if (p.prdctdn === "DUE") min = 0;
    else if (/^\d+$/.test(p.prdctdn || "")) min = Number(p.prdctdn);
    else min = Math.round((parseBusTime(p.prdtm) - parseBusTime(p.tmstmp)) / 60000);
    if (!Number.isFinite(min)) continue;
    const a = { route: String(p.rt), dest: p.des || "", min: Math.max(0, min) };
    if (p.rtdir) a.dir = p.rtdir.charAt(0); // "Eastbound" -> "E"
    if (p.dly === true || p.dly === "true" || p.prdctdn === "DLY") a.dly = true;
    (out.arrivals[id] ||= []).push(a);
  }
  for (const id of Object.keys(out.arrivals)) {
    out.arrivals[id] = out.arrivals[id].sort(byMinutes).slice(0, MAX_ARRIVALS);
  }

  for (const e of r.error || []) {
    if (e.stpid) out.notes[Number(e.stpid)] = shortNote(e.msg);
    else if (!Object.keys(out.arrivals).length) out.error = "bus data unavailable";
  }
  return out;
}

// Train Tracker ttarrivals JSON -> { arrivals: [...], endsHere? } or { error }
// endsHere: every listed train ends its run at this station (a terminal whose
// departures CTA hasn't listed yet).
export function parseTrain(body) {
  const r = body && body.ctatt;
  if (!r) return { error: "bad train response" };
  if (r.errCd && r.errCd !== "0") return { error: "train data unavailable" };
  const now = parseTrainTime(r.tmst);
  const arrivals = [];
  let skipped = 0;
  for (const e of r.eta || []) {
    // A train ending its run here (Red to Howard at Howard) can't be boarded: skip it.
    if (terminatesHere(e.destNm, e.staNm)) {
      skipped++;
      continue;
    }
    let min = Math.round((parseTrainTime(e.arrT) - (parseTrainTime(e.prdt) || now)) / 60000);
    if (e.isApp === "1") min = 0;
    if (!Number.isFinite(min)) continue;
    const a = { route: TRAIN_LINES[e.rt] || e.rt, dest: e.destNm || "", min: Math.max(0, min) };
    if (e.isDly === "1") a.dly = true;
    if (e.isSch === "1") a.sch = true;
    arrivals.push(a);
  }
  const out = { arrivals: arrivals.sort(byMinutes).slice(0, MAX_ARRIVALS) };
  if (!arrivals.length && skipped) out.endsHere = true;
  return out;
}

// True when a train's destination is the station it's arriving at.
// Compares names without case, punctuation or a "(...)" suffix: "Howard" = "Howard".
export function terminatesHere(destNm, staNm) {
  const norm = (s) => String(s || "").replace(/\(.*\)/g, "").toLowerCase().replace(/[^a-z0-9]/g, "");
  const d = norm(destNm);
  return d !== "" && d === norm(staNm);
}

function shortNote(msg) {
  if (!msg) return "No arrivals";
  if (/no service/i.test(msg)) return "No service now";
  if (/no arrival/i.test(msg)) return "No arrivals";
  return "No arrivals";
}

async function getJson(url) {
  const res = await fetch(url, { signal: AbortSignal.timeout(TIMEOUT_MS), headers: { accept: "application/json" } });
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  return res.json();
}

// One call for up to 10 bus stops. Never throws; never puts the key in an error message.
export async function fetchBus(stpids, key) {
  if (!stpids.length) return { arrivals: {}, notes: {} };
  const url = `${BUS_URL}?key=${encodeURIComponent(key)}&stpid=${stpids.join(",")}&format=json`;
  try {
    return parseBus(await getJson(url));
  } catch {
    return { arrivals: {}, notes: {}, error: "bus data unavailable" };
  }
}

// One call per 'L' station (mapid). max=30 because at a terminal most of the first
// results are trains ending there (skipped by parseTrain), not ones leaving.
export async function fetchTrain(mapid, key) {
  const url = `${TRAIN_URL}?key=${encodeURIComponent(key)}&mapid=${mapid}&max=30&outputType=JSON`;
  try {
    return parseTrain(await getJson(url));
  } catch {
    return { error: "train data unavailable" };
  }
}
