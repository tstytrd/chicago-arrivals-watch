import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { distanceMeters, nearest, findNearby, parseLatLon } from "../src/nearby.js";

const data = JSON.parse(readFileSync(new URL("../../data/stops.json", import.meta.url), "utf8"));

test("distance: one block on the Chicago grid is about 200 m", () => {
  // State St (0 E/W) to Dearborn (36 W): 1/8 mile = ~201 m.
  const d = distanceMeters(41.8781, -87.6278, 41.8781, -87.6302);
  assert.ok(d > 190 && d < 210, `got ${d}`);
});

test("nearest: respects radius and max, sorted nearest first", () => {
  const stops = [
    [1, "far", 41.9, -87.6],
    [2, "near", 41.8001, -87.6],
    [3, "nearer", 41.80005, -87.6],
    [4, "nearest", 41.8, -87.6],
  ];
  const got = nearest(stops, 41.8, -87.6, 100, 2);
  assert.deepEqual(got.map((s) => s.id), [4, 3]);
  assert.equal(got[0].dist, 0);
});

test("stops.json: bus ids < 30000, train ids are 4xxxx parent stations", () => {
  assert.ok(data.bus.length > 8000);
  assert.ok(data.train.length > 130);
  assert.ok(data.bus.every(([id]) => id < 30000));
  assert.ok(data.train.every(([id]) => id >= 40000 && id < 50000));
});

test("Clark & Lake in the Loop: Clark/Lake station first, buses within 400 m", () => {
  const got = findNearby(data, 41.8857, -87.6309);
  const trains = got.filter((s) => s.type === "train");
  const buses = got.filter((s) => s.type === "bus");
  assert.equal(trains[0].id, 40380);
  assert.equal(trains[0].name, "Clark/Lake");
  assert.ok(trains.length <= 2 && buses.length <= 3 && buses.length > 0);
  assert.ok(trains.every((s) => s.dist <= 800));
  assert.ok(buses.every((s) => s.dist <= 400));
  assert.equal(got[0].type, "train", "trains are listed first");
});

test("far from any stop (Lake Michigan): empty list", () => {
  assert.deepEqual(findNearby(data, 41.9, -87.4), []);
});

test("response stays far under the watch's ~8 KB budget", () => {
  const size = JSON.stringify({ stops: findNearby(data, 41.8857, -87.6309) }).length;
  assert.ok(size < 2000, `got ${size} bytes`);
});

test("parseLatLon: validation", () => {
  const p = (q) => parseLatLon(new URLSearchParams(q));
  assert.deepEqual(p("lat=41.88&lon=-87.63"), { lat: 41.88, lon: -87.63 });
  assert.ok(p("lat=41.88").error);
  assert.ok(p("lat=abc&lon=-87").error);
  assert.ok(p("lat=91&lon=0").error);
  assert.ok(p("lat=&lon=").error);
});
