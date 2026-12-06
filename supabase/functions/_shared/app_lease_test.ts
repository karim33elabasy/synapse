// deno test supabase/functions/_shared/app_lease_test.ts
// Signing and checking round trip with a TEST key made here (never the real one).
import { assert, assertEquals } from "jsr:@std/assert@1";
import {
  b64urlDecode,
  b64urlEncode,
  buildPayload,
  keyFromSeed,
  type LeaseInputs,
  seedFromText,
  signLease,
  verifyLease,
} from "./app_lease.ts";

const inputs: LeaseInputs = {
  org_id: "00000000-0000-4000-8000-000000000001",
  device_id: "00000000-0000-4000-8000-000000000002",
  member_id: "00000000-0000-4000-8000-000000000003",
  now: "2026-12-06T10:00:00.000Z",
  app_version: "2.4.0",
  platform: "windows",
  max_offline_days: 7,
  min_now: { default: "2.3.0", windows: "2.3.0" },
  min_next: { default: "2.4.0", windows: "2.4.0" },
  enforce_from: "2026-12-20T00:00:00.000Z",
  latest: { version: "2.4.0", notes_en: "Fixes", notes_ar: "إصلاحات" },
  download_base: "https://example.com/releases/download",
  download_page: "https://example.com/releases",
  downloads: {},
};

function testSeed(): Uint8Array {
  return crypto.getRandomValues(new Uint8Array(32));
}

Deno.test("a signed lease verifies with its public key", async () => {
  const key = await keyFromSeed(testSeed());
  const lease = await signLease(key, buildPayload(inputs));
  assertEquals(lease.kid.length, 16);
  const payload = await verifyLease(key.publicKey, lease);
  assert(payload !== null);
  assertEquals(payload.device_id, inputs.device_id);
  assertEquals(payload.valid_until, "2026-12-13T10:00:00.000Z");
  assertEquals(payload.latest.notes_ar, "إصلاحات");
});

Deno.test("a changed payload or another key fails", async () => {
  const key = await keyFromSeed(testSeed());
  const other = await keyFromSeed(testSeed());
  const lease = await signLease(key, buildPayload(inputs));
  const forged = { ...lease, payload: b64urlEncode(new TextEncoder().encode(JSON.stringify({
    ...buildPayload(inputs), valid_until: "2099-01-01T00:00:00.000Z" }))) };
  assertEquals(await verifyLease(key.publicKey, forged), null);
  assertEquals(await verifyLease(other.publicKey, lease), null);
  assertEquals(await verifyLease(key.publicKey, { ...lease, sig: "AAAA" }), null);
});

Deno.test("the same seed gives the same key id and public key", async () => {
  const seed = testSeed();
  const a = await keyFromSeed(seed);
  const b = await keyFromSeed(seedFromText(b64urlEncode(seed)));
  assertEquals(a.kid, b.kid);
  assertEquals(a.publicKey, b.publicKey);
  assertEquals(a.publicKey.length, 32);
});

Deno.test("offline days are kept between 1 and 90", () => {
  assertEquals(buildPayload({ ...inputs, max_offline_days: 0 }).max_offline_days, 30);
  assertEquals(buildPayload({ ...inputs, max_offline_days: 500 }).max_offline_days, 90);
  assertEquals(buildPayload({ ...inputs, max_offline_days: 1 }).valid_until, "2026-12-07T10:00:00.000Z");
});

Deno.test("base64url round trip", () => {
  const bytes = new Uint8Array([0, 255, 62, 63, 1]);
  assertEquals(b64urlDecode(b64urlEncode(bytes)), bytes);
});

// A fixed vector the Dart verifier test reuses (test/core/app_gate/fixtures/lease_vector.json): the seed is a
// public test value, never a real key.
Deno.test("the Dart test vector is stable", async () => {
  const seed = new Uint8Array(32).map((_, i) => i + 1);
  const key = await keyFromSeed(seed);
  const lease = await signLease(key, buildPayload(inputs));
  const again = await signLease(key, buildPayload(inputs));
  assertEquals(lease, again); // Ed25519 is deterministic
  if (Deno.args.includes("--print-vector")) {
    console.log(JSON.stringify({ public_key: b64urlEncode(key.publicKey), kid: key.kid, lease }));
  }
});
