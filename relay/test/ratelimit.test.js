import { test } from "node:test";
import assert from "node:assert/strict";
import { rateLimited } from "../src/index.js";

// A fake limiter that allows `max` calls per key.
function limiter(max) {
  const counts = new Map();
  const calls = [];
  return {
    calls,
    async limit({ key }) {
      calls.push(key);
      const n = (counts.get(key) || 0) + 1;
      counts.set(key, n);
      return { success: n <= max };
    },
  };
}

function req(headers) {
  return new Request("https://relay.example/arrivals?lat=41.88&lon=-87.63", { headers });
}

test("no bindings: never limited", async () => {
  assert.equal(await rateLimited(req({ "x-install-id": "a", "cf-connecting-ip": "1.2.3.4" }), {}), false);
});

test("per-install limit applies before the IP limit", async () => {
  const env = { RL_INSTALL: limiter(2), RL_IP: limiter(100) };
  const r = () => req({ "x-install-id": "abc", "cf-connecting-ip": "1.2.3.4" });
  assert.equal(await rateLimited(r(), env), false);
  assert.equal(await rateLimited(r(), env), false);
  assert.equal(await rateLimited(r(), env), true);
  // Another install on the same (shared) IP is not affected.
  assert.equal(await rateLimited(req({ "x-install-id": "def", "cf-connecting-ip": "1.2.3.4" }), env), false);
});

test("requests without an install id fall back to the IP limit", async () => {
  const env = { RL_INSTALL: limiter(1), RL_IP: limiter(2) };
  const r = () => req({ "cf-connecting-ip": "5.6.7.8" });
  assert.equal(await rateLimited(r(), env), false);
  assert.equal(await rateLimited(r(), env), false);
  assert.equal(await rateLimited(r(), env), true);
  assert.equal(env.RL_INSTALL.calls.length, 0);
});

test("very long install ids are cut to 64 characters", async () => {
  const env = { RL_INSTALL: limiter(5) };
  await rateLimited(req({ "x-install-id": "x".repeat(500) }), env);
  assert.equal(env.RL_INSTALL.calls[0].length, 64);
});
