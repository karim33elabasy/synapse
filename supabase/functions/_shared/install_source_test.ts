// deno test --allow-env supabase/functions/_shared/install_source_test.ts
// The install-source decision table, the App Store chain check with a TEST root made here, and the Play Integrity
// verdict with a mocked Google API and a TEST service-account key made here. No real key or token.
import { assert, assertEquals } from "jsr:@std/assert@1";
import * as x509 from "npm:@peculiar/x509@1.12.3";
import {
  APPLE_ROOT_G3,
  decideInstall,
  type InstallSettings,
  integrityNonce,
  playVerdictOk,
  verifyAppTransaction,
  verifyPlayToken,
} from "./install_source.ts";

const off: InstallSettings = { store_only: { windows: false, android: false, macos: false, ios: false }, store_urls: {} };
const on = (p: string): InstallSettings => ({
  store_only: { ...off.store_only, [p]: true },
  store_urls: { [p]: "https://store.example.com/synapse" },
});

Deno.test("decision table: platform × source × store-only", async () => {
  const cases: [string, string, InstallSettings, boolean][] = [
    ["windows", "direct", off, true],
    ["windows", "direct", on("windows"), false],
    ["windows", "sideload", on("windows"), false],
    ["windows", "store", on("windows"), true],
    ["android", "direct", on("android"), false],
    ["android", "play", on("android"), true],
    ["android", "direct", on("windows"), true],
    ["linux", "direct", on("windows"), true],
    ["macos", "direct", on("macos"), false],
  ];
  for (const [p, s, settings, allowed] of cases) {
    const d = await decideInstall(p, { source: s }, settings, {});
    assertEquals(d.allowed, allowed, `${p} ${s}`);
  }
  const linux = await decideInstall("linux", {}, on("windows"), {});
  assertEquals([linux.source, linux.enforced], ["direct", false]);
  const win = await decideInstall("windows", { source: "direct" }, on("windows"), {});
  assertEquals(win.store_url, "https://store.example.com/synapse");
});

Deno.test("Play Integrity on: the server's check decides, the app's claim does not", async () => {
  const settings = { ...on("android"), play_integrity_enabled: true };
  const yes = { verifyPlay: () => Promise.resolve(true) };
  const no = { verifyPlay: () => Promise.resolve(false) };
  assertEquals((await decideInstall("android", { source: "play", integrity_token: "t" }, settings, yes)).source, "store");
  const lied = await decideInstall("android", { source: "play", integrity_token: "t" }, settings, no);
  assertEquals([lied.source, lied.verified, lied.allowed], ["direct", true, false]);
  assertEquals((await decideInstall("android", { source: "play" }, settings, yes)).allowed, false, "no token");
  // Switch on but no secret: back to the installer package (client-reported).
  const noSecret = await decideInstall("android", { source: "play" }, settings, { verifyPlay: null });
  assertEquals([noSecret.source, noSecret.verified, noSecret.play_integrity], ["store", false, false]);
});

Deno.test("Apple: a store claim needs the signed AppTransaction", async () => {
  const s = on("macos");
  assertEquals((await decideInstall("macos", { source: "store" }, s, { verifyApple: () => Promise.resolve(true) })).allowed, false);
  assertEquals((await decideInstall("macos", { app_transaction: "a.b.c" }, s, { verifyApple: () => Promise.resolve(true) })).allowed, true);
  assertEquals((await decideInstall("macos", { app_transaction: "a.b.c" }, s, { verifyApple: () => Promise.resolve(false) })).source, "direct");
});

Deno.test("the pinned Apple root is Apple Root CA - G3", async () => {
  const der = Uint8Array.from(atob(APPLE_ROOT_G3), (c) => c.charCodeAt(0));
  const hash = new Uint8Array(await crypto.subtle.digest("SHA-256", der));
  const hex = Array.from(hash).map((b) => b.toString(16).padStart(2, "0")).join("");
  assertEquals(hex, "63343abfb89a6a03ebb57e9b3f5fa7be7c4f5c756f3017b3a8c488c3653e9179");
});

// A test chain: root → intermediate → leaf, all P-256, made here.
const alg = { name: "ECDSA", namedCurve: "P-256", hash: "SHA-256" };
async function chain() {
  const rootKeys = await crypto.subtle.generateKey(alg, true, ["sign", "verify"]);
  const intKeys = await crypto.subtle.generateKey(alg, true, ["sign", "verify"]);
  const leafKeys = await crypto.subtle.generateKey(alg, true, ["sign", "verify"]);
  const notBefore = new Date(Date.now() - 86_400_000);
  const notAfter = new Date(Date.now() + 86_400_000);
  const root = await x509.X509CertificateGenerator.createSelfSigned({
    serialNumber: "01", name: "CN=Test Root", notBefore, notAfter, keys: rootKeys, signingAlgorithm: alg,
  });
  const inter = await x509.X509CertificateGenerator.create({
    serialNumber: "02", subject: "CN=Test Intermediate", issuer: root.subject, notBefore, notAfter,
    publicKey: intKeys.publicKey, signingKey: rootKeys.privateKey, signingAlgorithm: alg,
  });
  const leaf = await x509.X509CertificateGenerator.create({
    serialNumber: "03", subject: "CN=Test Leaf", issuer: inter.subject, notBefore, notAfter,
    publicKey: leafKeys.publicKey, signingKey: intKeys.privateKey, signingAlgorithm: alg,
  });
  const b64 = (c: x509.X509Certificate) => btoa(String.fromCharCode(...new Uint8Array(c.rawData)));
  return { root: b64(root), x5c: [b64(leaf), b64(inter), b64(root)], leafKey: leafKeys.privateKey };
}

function b64url(bytes: Uint8Array): string {
  return btoa(String.fromCharCode(...bytes)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function jws(x5c: string[], key: CryptoKey, payload: unknown): Promise<string> {
  const enc = (o: unknown) => b64url(new TextEncoder().encode(JSON.stringify(o)));
  const input = enc({ alg: "ES256", x5c }) + "." + enc(payload);
  const sig = new Uint8Array(await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, new TextEncoder().encode(input)));
  return input + "." + b64url(sig);
}

Deno.test("AppTransaction: a chain to the trusted root, our bundle, Production", async () => {
  const c = await chain();
  const good = await jws(c.x5c, c.leafKey, { bundleId: "com.karimelabasy.synapse", environment: "Production" });
  const check = { roots: [c.root], bundleId: "com.karimelabasy.synapse", now: new Date(), requireAppleOids: false };
  assert((await verifyAppTransaction(good, check)) !== null);
  // Another root, the real Apple root, another bundle, Sandbox, a broken signature: all refused.
  const other = await chain();
  assertEquals(await verifyAppTransaction(good, { ...check, roots: [other.root] }), null);
  assertEquals(await verifyAppTransaction(good, { ...check, roots: [APPLE_ROOT_G3] }), null);
  const bundle = await jws(c.x5c, c.leafKey, { bundleId: "com.other.app", environment: "Production" });
  assertEquals(await verifyAppTransaction(bundle, check), null);
  const sandbox = await jws(c.x5c, c.leafKey, { bundleId: "com.karimelabasy.synapse", environment: "Sandbox" });
  assertEquals(await verifyAppTransaction(sandbox, check), null);
  const [h, p] = good.split(".");
  assertEquals(await verifyAppTransaction(`${h}.${p}.AAAA`, check), null);
  // Signed by a key that is not the leaf's.
  const forged = await jws(c.x5c, other.leafKey, { bundleId: "com.karimelabasy.synapse", environment: "Production" });
  assertEquals(await verifyAppTransaction(forged, check), null);
  // A test chain lacks Apple's marker extensions.
  assertEquals(await verifyAppTransaction(good, { ...check, requireAppleOids: true }), null);
  // Expired.
  assertEquals(await verifyAppTransaction(good, { ...check, now: new Date(Date.now() + 3 * 86_400_000) }), null);
});

Deno.test("Play verdict: package, nonce, time, recognised and licensed", async () => {
  const now = Date.UTC(2026, 11, 6, 10);
  const nonce = await integrityNonce("dev-1", now);
  const good = {
    requestDetails: { requestPackageName: "com.karimelabasy.synapse", nonce, timestampMillis: String(now) },
    appIntegrity: { appRecognitionVerdict: "PLAY_RECOGNIZED" },
    accountDetails: { appLicensingVerdict: "LICENSED" },
  };
  const check = { packageName: "com.karimelabasy.synapse", deviceId: "dev-1", nowMs: now };
  assert(await playVerdictOk(good, check));
  assert(!(await playVerdictOk({ ...good, appIntegrity: { appRecognitionVerdict: "UNRECOGNIZED_VERSION" } }, check)));
  assert(!(await playVerdictOk({ ...good, accountDetails: { appLicensingVerdict: "UNLICENSED" } }, check)));
  assert(!(await playVerdictOk(good, { ...check, deviceId: "dev-2" })), "another PC's nonce");
  assert(!(await playVerdictOk(good, { ...check, nowMs: now + 3_600_000 })), "an old token");
});

Deno.test("Play token: Google's API is asked with a signed service-account assertion", async () => {
  const keys = await crypto.subtle.generateKey(
    { name: "RSASSA-PKCS1-v1_5", modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: "SHA-256" },
    true, ["sign", "verify"]);
  const pkcs8 = new Uint8Array(await crypto.subtle.exportKey("pkcs8", keys.privateKey));
  const pem = "-----BEGIN PRIVATE KEY-----\n" + btoa(String.fromCharCode(...pkcs8)) + "\n-----END PRIVATE KEY-----\n";
  const now = Date.UTC(2026, 11, 6, 10);
  const nonce = await integrityNonce("dev-1", now);
  const calls: string[] = [];
  const fetchFn = (async (url: string | URL | Request, init?: RequestInit) => {
    calls.push(String(url));
    if (String(url).includes("oauth2")) {
      const assertion = new URLSearchParams(String(init!.body)).get("assertion")!;
      const [h, p, s] = assertion.split(".");
      const ok = await crypto.subtle.verify("RSASSA-PKCS1-v1_5", keys.publicKey,
        Uint8Array.from(atob(s.replace(/-/g, "+").replace(/_/g, "/") + "==".slice((s.length + 2) % 4 === 0 ? 2 : 0)), (c) => c.charCodeAt(0)),
        new TextEncoder().encode(h + "." + p));
      return new Response(JSON.stringify(ok ? { access_token: "test-access" } : {}), { status: ok ? 200 : 401 });
    }
    assertEquals((init!.headers as Record<string, string>).authorization, "Bearer test-access");
    return new Response(JSON.stringify({ tokenPayloadExternal: {
      requestDetails: { requestPackageName: "com.karimelabasy.synapse", nonce, timestampMillis: String(now) },
      appIntegrity: { appRecognitionVerdict: "PLAY_RECOGNIZED" },
      accountDetails: { appLicensingVerdict: "LICENSED" },
    } }));
  }) as typeof fetch;
  const sa = JSON.stringify({ client_email: "test@example.iam.gserviceaccount.com", private_key: pem });
  assert(await verifyPlayToken("token", {
    serviceAccountJson: sa, packageName: "com.karimelabasy.synapse", deviceId: "dev-1", fetchFn, nowMs: now,
  }));
  assertEquals(calls.length, 2);
  assert(calls[1].endsWith("/com.karimelabasy.synapse:decodeIntegrityToken"));
});
