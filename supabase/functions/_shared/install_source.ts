// Where the app was installed from, decided by the lease function (migration 20270512010100_app_version_gate_store).
//
// * Android: Play Integrity (appRecognitionVerdict PLAY_RECOGNIZED and appLicensingVerdict LICENSED, the token bound
//   to the PC and the time) when the console's switch is on and the service-account secret exists; otherwise the
//   installer package the app reports (weaker: client-reported).
// * macOS / iOS: the App Store's signed AppTransaction (StoreKit 2): the x5c chain must end at Apple Root CA - G3
//   (pinned below), every certificate valid now and signed by the next, the JWS signed by the leaf, the bundle id
//   ours and the environment Production. Without it the install is not from the store.
// * Windows: client-reported (the Store package identity the app reads); no server-side proof is available yet.
// * Linux: no store, never enforced.
import * as x509 from "npm:@peculiar/x509@1.12.3";

export type InstallSource = "store" | "direct" | "sideload" | "unknown";

export type InstallSettings = {
  store_only?: Record<string, boolean>;
  store_urls?: Record<string, string>;
  play_integrity_enabled?: boolean;
};

export type InstallEvidence = {
  source?: unknown;
  integrity_token?: unknown;
  app_transaction?: unknown;
};

export type InstallDecision = {
  source: InstallSource;
  /** Checked cryptographically by the server (Play Integrity or the App Store's signature). */
  verified: boolean;
  /** Store-only is on for this platform. */
  enforced: boolean;
  allowed: boolean;
  store_url: string | null;
  /** The app should send a Play Integrity token next time (switch on and secret present). */
  play_integrity: boolean;
};

export type InstallDeps = {
  /** Null when the Play Integrity secret is missing. */
  verifyPlay?: ((token: string) => Promise<boolean>) | null;
  verifyApple?: (jws: string) => Promise<boolean>;
};

const STORE_PLATFORMS = new Set(["windows", "android", "macos", "ios"]);

/** What the app said about itself, as one of the four sources. */
export function reportedSource(raw: unknown): InstallSource {
  const s = typeof raw === "string" ? raw.toLowerCase() : "";
  if (s === "store" || s === "play" || s === "appstore" || s === "msstore") return "store";
  if (s === "sideload") return "sideload";
  if (s === "direct") return "direct";
  return "unknown";
}

/** The decision table: platform × evidence × settings. */
export async function decideInstall(
  platform: string | null,
  evidence: InstallEvidence,
  settings: InstallSettings,
  deps: InstallDeps,
): Promise<InstallDecision> {
  const p = platform ?? "";
  const enforced = STORE_PLATFORMS.has(p) && settings.store_only?.[p] === true;
  const url = typeof settings.store_urls?.[p] === "string" && settings.store_urls![p] !== "" ? settings.store_urls![p] : null;
  const integrityOn = p === "android" && settings.play_integrity_enabled === true && typeof deps.verifyPlay === "function";
  let source = reportedSource(evidence.source);
  let verified = false;
  if (!STORE_PLATFORMS.has(p)) {
    return { source: source === "unknown" ? "direct" : source, verified: false, enforced: false, allowed: true,
      store_url: null, play_integrity: false };
  }
  if (integrityOn) {
    const token = typeof evidence.integrity_token === "string" ? evidence.integrity_token : "";
    source = token !== "" && await deps.verifyPlay!(token).catch(() => false) ? "store" : (token === "" ? "unknown" : "direct");
    verified = token !== "";
  } else if ((p === "macos" || p === "ios") && deps.verifyApple) {
    const jws = typeof evidence.app_transaction === "string" ? evidence.app_transaction : "";
    if (jws !== "") {
      source = await deps.verifyApple(jws).catch(() => false) ? "store" : "direct";
      verified = true;
    } else if (source === "store") {
      // Claimed without the App Store's signed proof.
      source = "unknown";
    }
  }
  return {
    source,
    verified,
    enforced,
    allowed: !enforced || source === "store",
    store_url: url,
    play_integrity: integrityOn,
  };
}

// ---------------------------------------------------------------- App Store (AppTransaction JWS)

/** Apple Root CA - G3 (DER, base64), SHA-256 63343abf…3e9179, valid until 2039. Public. */
export const APPLE_ROOT_G3 = "MIICQzCCAcmgAwIBAgIILcX8iNLFS5UwCgYIKoZIzj0EAwMwZzEbMBkGA1UEAwwSQXBwbGUgUm9vdCBDQSAtIEczMSYwJAYDVQQLDB1BcHBsZSBDZXJ0aWZpY2F0aW9uIEF1dGhvcml0eTETMBEGA1UECgwKQXBwbGUgSW5jLjELMAkGA1UEBhMCVVMwHhcNMTQwNDMwMTgxOTA2WhcNMzkwNDMwMTgxOTA2WjBnMRswGQYDVQQDDBJBcHBsZSBSb290IENBIC0gRzMxJjAkBgNVBAsMHUFwcGxlIENlcnRpZmljYXRpb24gQXV0aG9yaXR5MRMwEQYDVQQKDApBcHBsZSBJbmMuMQswCQYDVQQGEwJVUzB2MBAGByqGSM49AgEGBSuBBAAiA2IABJjpLz1AcqTtkyJygRMc3RCV8cWjTnHcFBbZDuWmBSp3ZHtfTjjTuxxEtX/1H7YyYl3J6YRbTzBPEVoA/VhYDKX1DyxNB0cTddqXl5dvMVztK517IDvYuVTZXpmkOlEKMaNCMEAwHQYDVR0OBBYEFLuw3qFYM4iapIqZ3r6966/ayySrMA8GA1UdEwEB/wQFMAMBAf8wDgYDVR0PAQH/BAQDAgEGMAoGCCqGSM49BAMDA2gAMGUCMQCD6cHEFl4aXTQY2e3v9GwOAEZLuN+yRhHFD/3meoyhpmvOwgPUnPWTxnS4at+qIxUCMG1mihDK1A3UT82NQz60imOlM27jbdoXt2QfyFMm+YhidDkLF1vLUagM6BgD56KyKA==";

function b64ToBytes(b64: string): Uint8Array<ArrayBuffer> {
  const raw = atob(b64);
  const out = new Uint8Array(raw.length);
  for (let i = 0; i < raw.length; i++) out[i] = raw.charCodeAt(i);
  return out;
}

function b64urlToBytes(text: string): Uint8Array<ArrayBuffer> {
  return b64ToBytes(text.replace(/-/g, "+").replace(/_/g, "/") + "===".slice((text.length + 3) % 4));
}

function sameBytes(a: Uint8Array, b: Uint8Array): boolean {
  if (a.length !== b.length) return false;
  for (let i = 0; i < a.length; i++) if (a[i] !== b[i]) return false;
  return true;
}

export type AppleCheck = {
  /** Trusted roots (DER, base64); Apple's G3 in production, a test root in the tests. */
  roots: string[];
  bundleId: string;
  now: Date;
  /** Apple's marker extensions on the leaf and the intermediate (off only for test chains). */
  requireAppleOids?: boolean;
  environment?: string;
};

/** The decoded AppTransaction when its signature chain, bundle id and environment are right; null otherwise. */
export async function verifyAppTransaction(jws: string, check: AppleCheck): Promise<Record<string, unknown> | null> {
  try {
    const parts = jws.split(".");
    if (parts.length !== 3) return null;
    const header = JSON.parse(new TextDecoder().decode(b64urlToBytes(parts[0])));
    if (header.alg !== "ES256" || !Array.isArray(header.x5c) || header.x5c.length < 2) return null;
    const chain = (header.x5c as string[]).map((c) => new x509.X509Certificate(b64ToBytes(c)));
    const last = chain[chain.length - 1];
    const trusted = check.roots.some((r) => sameBytes(new Uint8Array(last.rawData), b64ToBytes(r)));
    if (!trusted) return null;
    for (let i = 0; i < chain.length; i++) {
      const c = chain[i];
      if (check.now < c.notBefore || check.now > c.notAfter) return null;
      const issuer = chain[Math.min(i + 1, chain.length - 1)];
      if (!(await c.verify({ publicKey: issuer.publicKey, signatureOnly: true }))) return null;
    }
    if (check.requireAppleOids !== false) {
      if (!chain[0].getExtension("1.2.840.113635.100.6.11.1")) return null;
      if (!chain[1].getExtension("1.2.840.113635.100.6.2.1")) return null;
    }
    const leafKey = await chain[0].publicKey.export({ name: "ECDSA", namedCurve: "P-256" }, ["verify"]);
    const ok = await crypto.subtle.verify(
      { name: "ECDSA", hash: "SHA-256" },
      leafKey,
      b64urlToBytes(parts[2]),
      new TextEncoder().encode(parts[0] + "." + parts[1]),
    );
    if (!ok) return null;
    const payload = JSON.parse(new TextDecoder().decode(b64urlToBytes(parts[1])));
    if (payload.bundleId !== check.bundleId) return null;
    if (payload.environment !== (check.environment ?? "Production")) return null;
    return payload;
  } catch {
    return null;
  }
}

// ---------------------------------------------------------------- Google Play Integrity

/** The nonce the app sends for its PC in a 10-minute window (base64url of SHA-256 of "<device>:<window>"). */
export async function integrityNonce(deviceId: string, atMs: number): Promise<string> {
  const window = Math.floor(atMs / 600_000);
  const hash = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(deviceId + ":" + window)));
  let s = "";
  for (const b of hash) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

/** A decoded Play Integrity payload is good: our package, our PC's nonce (this or the last window), recent,
 * recognised by Play and licensed. */
export async function playVerdictOk(
  payload: Record<string, unknown>,
  check: { packageName: string; deviceId: string; nowMs: number },
): Promise<boolean> {
  const req = (payload.requestDetails ?? {}) as Record<string, unknown>;
  const app = (payload.appIntegrity ?? {}) as Record<string, unknown>;
  const account = (payload.accountDetails ?? {}) as Record<string, unknown>;
  if (req.requestPackageName !== check.packageName) return false;
  const nonces = [await integrityNonce(check.deviceId, check.nowMs),
    await integrityNonce(check.deviceId, check.nowMs - 600_000)];
  if (typeof req.nonce !== "string" || !nonces.includes(req.nonce)) return false;
  const ts = Number(req.timestampMillis);
  if (!Number.isFinite(ts) || Math.abs(check.nowMs - ts) > 900_000) return false;
  return app.appRecognitionVerdict === "PLAY_RECOGNIZED" && account.appLicensingVerdict === "LICENSED";
}

type ServiceAccount = { client_email: string; private_key: string; token_uri?: string };

function pemToDer(pem: string): Uint8Array<ArrayBuffer> {
  return b64ToBytes(pem.replace(/-----[A-Z ]+-----/g, "").replace(/\s+/g, ""));
}

function b64url(bytes: Uint8Array): string {
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

/** Decodes a token with Google's API (service account from the Edge Function secret) and checks the verdict. */
export async function verifyPlayToken(
  token: string,
  opts: { serviceAccountJson: string; packageName: string; deviceId: string; fetchFn?: typeof fetch; nowMs?: number },
): Promise<boolean> {
  const f = opts.fetchFn ?? fetch;
  const nowMs = opts.nowMs ?? Date.now();
  const sa = JSON.parse(opts.serviceAccountJson) as ServiceAccount;
  const tokenUri = sa.token_uri ?? "https://oauth2.googleapis.com/token";
  const enc = (o: unknown) => b64url(new TextEncoder().encode(JSON.stringify(o)));
  const iat = Math.floor(nowMs / 1000);
  const unsigned = enc({ alg: "RS256", typ: "JWT" }) + "." + enc({
    iss: sa.client_email, scope: "https://www.googleapis.com/auth/playintegrity", aud: tokenUri, iat, exp: iat + 600,
  });
  const key = await crypto.subtle.importKey("pkcs8", pemToDer(sa.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const sig = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned)));
  const auth = await f(tokenUri, {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: unsigned + "." + b64url(sig) }),
  });
  if (!auth.ok) return false;
  const access = (await auth.json()).access_token;
  const res = await f(`https://playintegrity.googleapis.com/v1/${opts.packageName}:decodeIntegrityToken`, {
    method: "POST",
    headers: { "content-type": "application/json", authorization: `Bearer ${access}` },
    body: JSON.stringify({ integrity_token: token }),
  });
  if (!res.ok) return false;
  const payload = (await res.json()).tokenPayloadExternal;
  return payload ? playVerdictOk(payload, { packageName: opts.packageName, deviceId: opts.deviceId, nowMs }) : false;
}
