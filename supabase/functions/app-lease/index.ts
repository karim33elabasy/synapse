// app-lease: the app's signed offline lease (migration 20270512010000_app_version_gate). The app calls it on every
// connection with its member's token: POST {"device_id", "version", "platform"}. The database checks the member and
// the PC (app_lease_inputs, as the caller) and gives the facts; this function signs them with Ed25519 and returns
// {"lease": {v, kid, payload, sig}}. GET answers the public key and its id (public, for the app's key list).
// The signing seed: the Edge Function secret APP_LEASE_SEED (base64 of 32 bytes) when set, else the one generated
// inside the database in Vault (`app_lease_seed`), read with the service role. It is never logged or returned.
// Deployed with verify_jwt off like the others: the database checks the token. Errors are { "code": "<code>" } only.
// Store-only install (migration 20270512010100): the body may also carry "source" (what the app read about its own
// install), "integrity_token" (Android, Play Integrity) and "app_transaction" (macOS/iOS, the App Store's signed
// AppTransaction). install_source.ts decides the source (verified where it can), it is recorded on the PC with the
// service role (_app_lease_record) and signed into the lease as "install". Play Integrity needs the secret
// PLAY_INTEGRITY_SERVICE_ACCOUNT (a Google Cloud service-account JSON linked to the Play Console app).
import { createClient } from "npm:@supabase/supabase-js@2";
import { b64urlEncode, buildPayload, keyFromSeed, type LeaseInputs, type LeaseKey, seedFromText, signLease } from "../_shared/app_lease.ts";
import { APPLE_ROOT_G3, decideInstall, verifyAppTransaction, verifyPlayToken } from "../_shared/install_source.ts";

const APP_ID = "com.karimelabasy.synapse";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const VERSION = /^[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,6}$/;
const PLATFORMS = new Set(["windows", "android", "macos", "linux", "ios"]);

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
const fail = (status: number, code: string) => json(status, { code });

let cachedKey: Promise<LeaseKey> | null = null;

function signingKey(url: string, serviceKey: string): Promise<LeaseKey> {
  if (cachedKey === null) {
    cachedKey = (async () => {
      const fromEnv = Deno.env.get("APP_LEASE_SEED");
      if (fromEnv && fromEnv.trim() !== "") return keyFromSeed(seedFromText(fromEnv));
      const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
      const { data, error } = await admin.rpc("_app_lease_seed");
      if (error || typeof data !== "string") throw new Error("seed_unavailable");
      return keyFromSeed(seedFromText(data));
    })();
    cachedKey.catch(() => (cachedKey = null));
  }
  return cachedKey;
}

import { withCors } from "../_shared/cors.ts";

Deno.serve(withCors(async (req: Request) => {
  try {
    const url = Deno.env.get("SUPABASE_URL")!;
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    if (req.method === "GET") {
      const key = await signingKey(url, serviceKey);
      return json(200, { kid: key.kid, public_key: b64urlEncode(key.publicKey), alg: "Ed25519" });
    }
    if (req.method !== "POST") return fail(405, "method_not_allowed");
    let body: Record<string, unknown>;
    try {
      body = await req.json();
    } catch {
      return fail(400, "invalid_input");
    }
    const device = typeof body.device_id === "string" && UUID.test(body.device_id) ? body.device_id : null;
    if (device === null) return fail(400, "invalid_input");
    const version = typeof body.version === "string" && VERSION.test(body.version) ? body.version : null;
    const platform = typeof body.platform === "string" && PLATFORMS.has(body.platform) ? body.platform : null;
    const auth = req.headers.get("Authorization") ?? "";
    if (!auth.startsWith("Bearer ")) return fail(401, "not_allowed");

    const caller = createClient(url, anonKey, {
      global: { headers: { Authorization: auth } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data, error } = await caller.rpc("app_lease_inputs", {
      p_device: device,
      p_version: version,
      p_platform: platform,
    });
    if (error || data === null || typeof data !== "object") {
      // An expired or refused token answers 401 so the app refreshes its session and asks again.
      if (error && (error.code === "PGRST301" || error.code === "PGRST303" || /jwt/i.test(error.message ?? ""))) {
        return fail(401, "not_allowed");
      }
      return fail(403, "not_allowed");
    }
    const inputs = data as LeaseInputs;
    const playSecret = Deno.env.get("PLAY_INTEGRITY_SERVICE_ACCOUNT") ?? "";
    const install = await decideInstall(platform, body, inputs, {
      verifyPlay: playSecret.trim() === "" ? null : (token: string) =>
        verifyPlayToken(token, { serviceAccountJson: playSecret, packageName: APP_ID, deviceId: device }),
      verifyApple: async (jws: string) =>
        (await verifyAppTransaction(jws, { roots: [APPLE_ROOT_G3], bundleId: APP_ID, now: new Date() })) !== null,
    });
    const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
    await admin.rpc("_app_lease_record", { p_device: device, p_source: install.source, p_verified: install.verified });
    const key = await signingKey(url, serviceKey);
    const lease = await signLease(key, buildPayload({ ...inputs, install }));
    return json(200, { lease });
  } catch {
    return fail(500, "server_error");
  }
}));
