// The app's offline lease (migration 20270512010000_app_version_gate): what the server signs on each connection
// and the app checks offline. Pure helpers, no I/O: the Edge Function `app-lease` and its test use them.
//
// A lease is {"v":1,"kid":"<16 hex>","payload":"<base64url of the UTF-8 JSON>","sig":"<base64url Ed25519 signature
// of the payload's bytes>"}. The app verifies the signature over the exact payload bytes before reading them, with
// the public key of that kid (it holds a list, so the key can be rotated: ship the new public key first).

export type LeaseInputs = {
  org_id: string;
  device_id: string;
  member_id: string;
  now: string;
  app_version: string | null;
  platform: string | null;
  max_offline_days: number;
  min_now: Record<string, string>;
  min_next: Record<string, string>;
  enforce_from: string | null;
  latest: { version: string; notes_en?: string; notes_ar?: string };
  download_base: string;
  download_page: string;
  downloads: Record<string, string>;
  store_only?: Record<string, boolean>;
  store_urls?: Record<string, string>;
  play_integrity_enabled?: boolean;
  /** Where this PC's app came from and whether it may run (migration 20270512010100, `install_source.ts`). */
  install?: {
    source: string;
    verified: boolean;
    enforced: boolean;
    allowed: boolean;
    store_url: string | null;
    play_integrity: boolean;
  };
};

export type LeasePayload = LeaseInputs & {
  v: 1;
  issued_at: string;
  valid_until: string;
};

export type Lease = { v: 1; kid: string; payload: string; sig: string };

// PKCS#8 header of an Ed25519 private key; the 32-byte seed follows it.
const PKCS8_PREFIX = new Uint8Array([0x30, 0x2e, 0x02, 0x01, 0x00, 0x30, 0x05, 0x06, 0x03, 0x2b, 0x65, 0x70, 0x04, 0x22, 0x04, 0x20]);
const DAY_MS = 86_400_000;

export function b64urlEncode(bytes: Uint8Array): string {
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

export function b64urlDecode(text: string): Uint8Array<ArrayBuffer> {
  const b64 = text.replace(/-/g, "+").replace(/_/g, "/") + "===".slice((text.length + 3) % 4);
  const raw = atob(b64);
  const out = new Uint8Array(raw.length);
  for (let i = 0; i < raw.length; i++) out[i] = raw.charCodeAt(i);
  return out;
}

/** A 32-byte seed from its base64 (standard or url-safe) text. Throws on any other length. */
export function seedFromText(text: string): Uint8Array<ArrayBuffer> {
  const seed = b64urlDecode(text.trim().replace(/=+$/, ""));
  if (seed.length !== 32) throw new Error("bad_seed");
  return seed;
}

export type LeaseKey = { kid: string; privateKey: CryptoKey; publicKey: Uint8Array };

/** The signing key, its raw public key and its id (first 16 hex digits of SHA-256 of the public key). */
export async function keyFromSeed(seed: Uint8Array): Promise<LeaseKey> {
  const pkcs8 = new Uint8Array(PKCS8_PREFIX.length + 32);
  pkcs8.set(PKCS8_PREFIX);
  pkcs8.set(seed, PKCS8_PREFIX.length);
  const privateKey = await crypto.subtle.importKey("pkcs8", pkcs8, { name: "Ed25519" }, true, ["sign"]);
  const jwk = await crypto.subtle.exportKey("jwk", privateKey);
  const publicKey = b64urlDecode(jwk.x!);
  const hash = new Uint8Array(await crypto.subtle.digest("SHA-256", publicKey));
  const kid = Array.from(hash.slice(0, 8)).map((b) => b.toString(16).padStart(2, "0")).join("");
  return { kid, privateKey, publicKey };
}

/** The payload: the inputs, issued now (server time), valid for max_offline_days. */
export function buildPayload(inputs: LeaseInputs): LeasePayload {
  const issued = new Date(inputs.now);
  if (Number.isNaN(issued.getTime())) throw new Error("bad_time");
  const days = Math.min(90, Math.max(1, Math.trunc(Number(inputs.max_offline_days) || 30)));
  return {
    ...inputs,
    max_offline_days: days,
    v: 1,
    issued_at: issued.toISOString(),
    valid_until: new Date(issued.getTime() + days * DAY_MS).toISOString(),
  };
}

export async function signLease(key: LeaseKey, payload: LeasePayload): Promise<Lease> {
  const bytes = new TextEncoder().encode(JSON.stringify(payload));
  const sig = new Uint8Array(await crypto.subtle.sign({ name: "Ed25519" }, key.privateKey, bytes));
  return { v: 1, kid: key.kid, payload: b64urlEncode(bytes), sig: b64urlEncode(sig) };
}

/** The payload when the signature is good for this public key; null otherwise (the app's check, in TypeScript). */
export async function verifyLease(publicKey: Uint8Array, lease: Lease): Promise<LeasePayload | null> {
  try {
    const key = await crypto.subtle.importKey("raw", publicKey as BufferSource, { name: "Ed25519" }, false, ["verify"]);
    const bytes = b64urlDecode(lease.payload);
    const ok = await crypto.subtle.verify({ name: "Ed25519" }, key, b64urlDecode(lease.sig), bytes);
    return ok ? JSON.parse(new TextDecoder().decode(bytes)) as LeasePayload : null;
  } catch {
    return null;
  }
}
