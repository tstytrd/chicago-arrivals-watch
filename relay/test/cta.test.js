import { test, beforeEach, afterEach } from "node:test";
import assert from "node:assert/strict";
import { parseBus, parseTrain, parseBusTime, terminatesHere } from "../src/cta.js";
import { arrivalsFor } from "../src/index.js";

// Shapes follow CTA's Bus Tracker v3 and Train Tracker docs; values are made up.
const busSample = {
  "bustime-response": {
    prd: [
      { tmstmp: "20261221 14:00", typ: "A", stpid: "1864", rt: "22", rtdir: "Northbound", des: "Howard", prdtm: "20261221 14:12", dly: false, prdctdn: "12" },
      { tmstmp: "20261221 14:00", typ: "A", stpid: "1864", rt: "36", rtdir: "Northbound", des: "Devon/Clark", prdtm: "20261221 14:01", dly: false, prdctdn: "DUE" },
      { tmstmp: "20261221 14:00", typ: "A", stpid: "1864", rt: "22", rtdir: "Northbound", des: "Howard", prdtm: "20261221 14:05", dly: false, prdctdn: "5" },
      { tmstmp: "20261221 14:00", typ: "A", stpid: "1864", rt: "22", rtdir: "Northbound", des: "Howard", prdtm: "20261221 14:25", dly: false, prdctdn: "25" },
      { tmstmp: "20261221 14:00", typ: "A", stpid: "15904", rt: "134", rtdir: "Eastbound", des: "Stockton/Arlington", prdtm: "20261221 14:09", dly: true, prdctdn: "DLY" },
    ],
    error: [{ stpid: "1885", msg: "No service scheduled" }],
  },
};

const trainSample = {
  ctatt: {
    tmst: "2026-12-21T14:00:00", errCd: "0", errNm: null,
    eta: [
      { staId: "40380", rt: "Brn", destNm: "Kimball", prdt: "2026-12-21T14:00:00", arrT: "2026-12-21T14:07:30", isApp: "0", isSch: "0", isDly: "0" },
      { staId: "40380", rt: "Blue", destNm: "O'Hare", prdt: "2026-12-21T14:00:00", arrT: "2026-12-21T14:01:00", isApp: "1", isSch: "0", isDly: "0" },
      { staId: "40380", rt: "G", destNm: "Harlem/Lake", prdt: "2026-12-21T14:00:00", arrT: "2026-12-21T14:04:00", isApp: "0", isSch: "1", isDly: "1" },
      { staId: "40380", rt: "Org", destNm: "Midway", prdt: "2026-12-21T14:00:00", arrT: "2026-12-21T14:20:00", isApp: "0", isSch: "0", isDly: "0" },
    ],
  },
};

test("parseBusTime handles with and without seconds", () => {
  assert.equal(parseBusTime("20261221 14:05:30") - parseBusTime("20261221 14:05"), 30000);
  assert.ok(Number.isNaN(parseBusTime("garbage")));
});

test("parseBus: per-stop arrivals sorted, max 3, DUE=0, DLY uses times", () => {
  const r = parseBus(busSample);
  assert.equal(r.error, undefined);
  assert.deepEqual(r.arrivals[1864], [
    { route: "36", dest: "Devon/Clark", min: 0, dir: "N" },
    { route: "22", dest: "Howard", min: 5, dir: "N" },
    { route: "22", dest: "Howard", min: 12, dir: "N" },
  ]);
  assert.deepEqual(r.arrivals[15904], [{ route: "134", dest: "Stockton/Arlington", min: 9, dir: "E", dly: true }]);
  assert.equal(r.notes[1885], "No service now");
});

test("parseBus: key or request error -> error, no crash", () => {
  const r = parseBus({ "bustime-response": { error: [{ msg: "Invalid API access key supplied" }] } });
  assert.equal(r.error, "bus data unavailable");
  assert.equal(parseBus({}).error, "bad bus response");
});

test("parseTrain: line names, approaching=0, flags, sorted, max 3", () => {
  const r = parseTrain(trainSample);
  assert.deepEqual(r.arrivals, [
    { route: "Blue", dest: "O'Hare", min: 0 },
    { route: "Green", dest: "Harlem/Lake", min: 4, dly: true, sch: true },
    { route: "Brown", dest: "Kimball", min: 8 },
  ]);
});

test("parseTrain: CTA error code -> error", () => {
  assert.equal(parseTrain({ ctatt: { errCd: "101", errNm: "Invalid API key" } }).error, "train data unavailable");
});

// --- arrivalsFor with a fake fetch ---
let realFetch, calls;
beforeEach(() => {
  realFetch = globalThis.fetch;
  calls = [];
  globalThis.fetch = async (url) => {
    calls.push(String(url));
    const body = String(url).includes("bustime") ? busSample : trainSample;
    return new Response(JSON.stringify(body), { status: 200 });
  };
});
afterEach(() => { globalThis.fetch = realFetch; });

const nearby = [
  { id: 40380, name: "Clark/Lake", dist: 5, type: "train" },
  { id: 1864, name: "Clark & Lake", dist: 24, type: "bus" },
  { id: 1885, name: "Dearborn & Wacker/Lake", dist: 136, type: "bus" },
];

test("arrivalsFor: one bus call for all stops, notes, no train key -> note", async () => {
  const out = await arrivalsFor(nearby, { CTA_BUS_KEY: "k" }, 1_000_000);
  assert.equal(calls.length, 1);
  assert.match(calls[0], /stpid=1864,1885/);
  assert.equal(out[0].note, "Train times not set up");
  assert.deepEqual(out[0].arrivals, []);
  assert.equal(out[1].arrivals.length, 3);
  assert.equal(out[1].note, undefined);
  assert.equal(out[2].note, "No service now");
  assert.ok(out.every((s) => !("error" in s)));
});

test("arrivalsFor: cache reused within 25 s, refreshed after", async () => {
  const env = { CTA_BUS_KEY: "k", CTA_TRAIN_KEY: "t" };
  const t0 = 2_000_000;
  await arrivalsFor(nearby, env, t0);
  const first = calls.length; // 1 bus + 1 train
  assert.equal(first, 2);
  const again = await arrivalsFor(nearby, env, t0 + 10_000);
  assert.equal(calls.length, first, "no new CTA calls inside the cache window");
  assert.equal(again[0].arrivals[0].route, "Blue");
  await arrivalsFor(nearby, env, t0 + 30_000);
  assert.equal(calls.length, first + 2, "refetched after it expired");
});

test("arrivalsFor: CTA down -> note, not a crash; response stays small", async () => {
  globalThis.fetch = async () => new Response("oops", { status: 503 });
  const out = await arrivalsFor(nearby, { CTA_BUS_KEY: "k", CTA_TRAIN_KEY: "t" }, 9_000_000);
  assert.equal(out[1].note, "Bus times unavailable");
  assert.equal(out[0].note, "Train times unavailable");
  assert.ok(JSON.stringify({ stops: out }).length < 8000);
});

test("terminatesHere: same station, ignoring case, punctuation and (...)", () => {
  assert.equal(terminatesHere("Howard", "Howard"), true);
  assert.equal(terminatesHere("Harlem/Lake", "Harlem/Lake"), true);
  assert.equal(terminatesHere("Kimball", "Kimball (Brown)"), true);
  assert.equal(terminatesHere("95th/Dan Ryan", "Howard"), false);
  assert.equal(terminatesHere("Harlem/Lake", "Harlem (Forest Park Branch)"), false);
  assert.equal(terminatesHere("", "Howard"), false);
  assert.equal(terminatesHere("Loop", undefined), false);
});

test("parseTrain: skips trains that end their run at this station", () => {
  const eta = (rt, destNm, arr) => ({ staId: "40900", staNm: "Howard", rt, destNm,
    prdt: "2026-12-21T14:00:00", arrT: arr, isApp: "0", isSch: "0", isDly: "0" });
  const r = parseTrain({ ctatt: { tmst: "2026-12-21T14:00:00", errCd: "0", eta: [
    eta("Red", "Howard", "2026-12-21T14:01:00"),
    eta("Y", "Howard", "2026-12-21T14:02:00"),
    eta("Red", "95th/Dan Ryan", "2026-12-21T14:03:00"),
    eta("P", "Linden", "2026-12-21T14:05:00"),
  ] } });
  assert.deepEqual(r.arrivals.map((a) => `${a.route}>${a.dest}`), ["Red>95th/Dan Ryan", "Purple>Linden"]);
});
test("parseTrain: only trains ending here -> endsHere, no arrivals", () => {
  const r = parseTrain({ ctatt: { tmst: "2026-12-21T14:00:00", errCd: "0", eta: [
    { staNm: "Kimball", rt: "Brn", destNm: "Kimball", prdt: "2026-12-21T14:00:00", arrT: "2026-12-21T14:04:00", isApp: "0", isSch: "0", isDly: "0" },
  ] } });
  assert.deepEqual(r, { arrivals: [], endsHere: true });
  assert.equal(parseTrain({ ctatt: { tmst: "2026-12-21T14:00:00", errCd: "0", eta: [] } }).endsHere, undefined);
});