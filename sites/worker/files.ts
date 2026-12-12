// Clinic files on R2 (owner rule: all clinic storage on Cloudflare R2, one quota per clinic). Served on the app host
// only: `https://app.<root>/_files/...`. Bill photos, vendor bill photos, patient files and the clinic logo.
//
//   PUT    /_files/o/<key>     bytes in the body; the member's Supabase JWT in `Authorization: Bearer`
//   GET    /_files/o/<key>     the file (same header)
//   DELETE /_files/o/<key>     removes it and frees the clinic's quota
//   POST   /_files/link/<key>  {url}: a link that opens the file for 10 minutes without the header (for viewers)
//   GET    /_files/s/<key>?e=<exp>&s=<sig>   that link
//
// The Worker never decides who may do what: it forwards the caller's own JWT to PostgREST, which verifies it against
// the project's keys, and the SQL functions `clinic_file_begin / open / remove` (migration 20270570010000) run AS the
// caller: membership of the clinic named in the key, the permission of the area, the per-person upload rate and the
// clinic quota (counted at once under a per-clinic lock). The Worker checks the bytes: the type comes from the magic
// bytes and must match the key's extension, at most 5 MB (logo 1 MB); pictures are rebuilt without metadata (EXIF /
// GPS of a phone photo, ICC, comments; `cleanImage` of the site editor). Objects live in R2 under `clinic/<key>`,
// a prefix no other route of this Worker reads.

import { cleanImage } from "./media.ts";

export const FILES_PREFIX = "/_files/";
export const R2_PREFIX = "clinic/";
export const FILE_MAX_BYTES = 5 * 1024 * 1024;
export const LOGO_MAX_BYTES = 1024 * 1024;
export const LINK_SECONDS = 600;

const U = "[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}";
/** The only key shapes (the SQL checks the same shapes again). */
export const FILE_KEY = new RegExp(
  `^${U}/(?:expenses/(?:vb-)?${U}\\.(?:jpg|png|pdf)|patients/${U}/${U}\\.(?:jpg|png|pdf)|logo\\.(?:png|jpg))$`,
);
const TYPE_OF_EXT: Record<string, string> = { jpg: "image/jpeg", png: "image/png", pdf: "application/pdf" };

interface R2Obj {
  body: ReadableStream;
  size?: number;
  httpMetadata?: { contentType?: string };
}
export interface FilesEnv {
  SITES: {
    get(key: string): Promise<R2Obj | null>;
    put(key: string, value: Uint8Array, opts?: Record<string, unknown>): Promise<unknown>;
    delete?(key: string): Promise<void>;
  };
  SUPABASE_URL: string;
  SUPABASE_ANON_KEY: string;
  SITES_SECRET: string;
  ROOT_DOMAIN: string;
  /** Per-IP limit of the file routes at the edge (the SQL per-person upload limit is the authority). */
  FILES_LIMIT?: { limit(o: { key: string }): Promise<{ success: boolean }> };
}

/** The type of a file from its first bytes: JPEG, PNG, WebP or PDF; null for anything else. */
export function sniffFile(b: Uint8Array): string | null {
  if (b.length >= 3 && b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return "image/jpeg";
  if (b.length >= 8 && b[0] === 0x89 && b[1] === 0x50 && b[2] === 0x4e && b[3] === 0x47 && b[4] === 0x0d && b[5] === 0x0a) {
    return "image/png";
  }
  if (b.length >= 12 && String.fromCharCode(...b.subarray(0, 4)) === "RIFF" && String.fromCharCode(...b.subarray(8, 12)) === "WEBP") {
    return "image/webp";
  }
  if (b.length >= 5 && String.fromCharCode(...b.subarray(0, 5)) === "%PDF-") return "application/pdf";
  return null;
}

/** What the browser may do with a served file: nothing active (a PDF viewer is fine, scripts and frames are not). */
function fileHeaders(origin: string | null, appOrigin: string, extra: Record<string, string>): Headers {
  const h = new Headers({
    "X-Content-Type-Options": "nosniff",
    "Referrer-Policy": "no-referrer",
    "X-Robots-Tag": "noindex, nofollow",
    "Strict-Transport-Security": "max-age=31536000",
    "Cross-Origin-Resource-Policy": "same-site",
  });
  if (origin === appOrigin) {
    h.set("Access-Control-Allow-Origin", appOrigin);
    h.set("Vary", "Origin");
  }
  for (const [k, v] of Object.entries(extra)) h.set(k, v);
  return h;
}

const enc = new TextEncoder();
async function sign(secret: string, msg: string): Promise<string> {
  const key = await crypto.subtle.importKey("raw", enc.encode(`clinic-file|${secret}`), { name: "HMAC", hash: "SHA-256" }, false, [
    "sign",
  ]);
  let s = "";
  for (const x of new Uint8Array(await crypto.subtle.sign("HMAC", key, enc.encode(msg)))) s += String.fromCharCode(x);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}
function same(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let d = 0;
  for (let i = 0; i < a.length; i++) d |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return d === 0;
}

/** A link to [key] that works until [exp] (seconds since 1970). */
export async function signedPath(secret: string, key: string, exp: number): Promise<string> {
  return `${FILES_PREFIX}s/${key}?e=${exp}&s=${await sign(secret, `${key}|${exp}`)}`;
}

class Refusal extends Error {
  status: number;
  code: string;
  constructor(status: number, code: string) {
    super(code);
    this.status = status;
    this.code = code;
  }
}

const STATUS: Record<string, number> = {
  bad_key: 400,
  invalid_value: 400,
  not_allowed: 403,
  not_found: 404,
  rate_limited: 429,
  quota: 507,
};

/** Calls an RPC as the caller (their JWT); PostgREST verifies the token. Refusals become [Refusal]. */
async function asCaller<T>(env: FilesEnv, jwt: string, fn: string, args: Record<string, unknown>): Promise<T> {
  let r: Response;
  try {
    r = await fetch(`${env.SUPABASE_URL}/rest/v1/rpc/${fn}`, {
      method: "POST",
      headers: { apikey: env.SUPABASE_ANON_KEY, authorization: `Bearer ${jwt}`, "content-type": "application/json" },
      body: JSON.stringify(args),
    });
  } catch {
    throw new Refusal(502, "server_error");
  }
  const data = await r.json().catch(() => null);
  if (r.ok) return data as T;
  const msg = (data && typeof data === "object" ? (data as { message?: string }).message : "") ?? "";
  if (r.status === 401 || /jwt/i.test(msg)) throw new Refusal(401, "unauthorized");
  if (msg in STATUS) throw new Refusal(STATUS[msg], msg);
  // Licence and other plain refusals of the database (`licence_read_only`, ...): forbidden, the code passed on.
  if (r.status < 500 && /^[a-z_]{3,40}$/.test(msg)) throw new Refusal(403, msg);
  throw new Refusal(502, "server_error");
}

/** The bearer token of the request when it looks like a JWT, else null. */
export function bearer(req: Request): string | null {
  const a = req.headers.get("authorization") ?? "";
  const m = /^Bearer ([A-Za-z0-9_-]{10,4000}\.[A-Za-z0-9_-]{10,8000}\.[A-Za-z0-9_-]{10,1000})$/.exec(a);
  return m ? m[1] : null;
}

async function readBytes(req: Request, max: number): Promise<Uint8Array | null> {
  const declared = Number(req.headers.get("content-length") ?? "0");
  if (!Number.isFinite(declared) || declared > max) return null;
  if (!req.body) return new Uint8Array(0);
  const reader = req.body.getReader();
  const chunks: Uint8Array[] = [];
  let size = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    size += value.byteLength;
    if (size > max) {
      await reader.cancel().catch(() => {});
      return null;
    }
    chunks.push(value);
  }
  const all = new Uint8Array(size);
  let at = 0;
  for (const c of chunks) {
    all.set(c, at);
    at += c.byteLength;
  }
  return all;
}

/** Handles `/_files/*` on the app host. */
export async function filesRoute(req: Request, env: FilesEnv, url: URL): Promise<Response> {
  const appOrigin = `https://app.${env.ROOT_DOMAIN}`;
  const origin = req.headers.get("origin");
  const json = (status: number, body: unknown, extra: Record<string, string> = {}) =>
    new Response(JSON.stringify(body), {
      status,
      headers: fileHeaders(origin, appOrigin, { "content-type": "application/json", "cache-control": "no-store", ...extra }),
    });
  // The web build (same origin) and the desktop / mobile apps (no Origin). Any other site is refused outright.
  if (origin !== null && origin !== appOrigin) return json(403, { code: "origin" });
  if (req.method === "OPTIONS") {
    return new Response(null, {
      status: 204,
      headers: fileHeaders(origin, appOrigin, {
        "Access-Control-Allow-Methods": "GET, PUT, POST, DELETE",
        "Access-Control-Allow-Headers": "authorization, content-type",
        "Access-Control-Max-Age": "600",
        "cache-control": "no-store",
      }),
    });
  }
  const rest = url.pathname.slice(FILES_PREFIX.length);
  const slash = rest.indexOf("/");
  const verb = slash < 0 ? rest : rest.slice(0, slash);
  const key = slash < 0 ? "" : rest.slice(slash + 1);
  if (!FILE_KEY.test(key) || !["o", "link", "s"].includes(verb)) return json(404, { code: "not_found" });
  const ip = req.headers.get("cf-connecting-ip") ?? "";
  if (env.FILES_LIMIT && ip && !(await env.FILES_LIMIT.limit({ key: ip })).success) return json(429, { code: "rate_limited" });

  const serve = async (mime: string | null): Promise<Response> => {
    const obj = await env.SITES.get(R2_PREFIX + key);
    if (!obj) return json(404, { code: "not_found" });
    const type = mime ?? obj.httpMetadata?.contentType ?? "application/octet-stream";
    return new Response(req.method === "HEAD" ? null : obj.body, {
      headers: fileHeaders(origin, appOrigin, {
        "content-type": type,
        "cache-control": "private, no-store",
        "content-disposition": "inline",
        // A picture opened on its own can run nothing; a PDF keeps the browser's own viewer (a sandbox blocks it).
        ...(type === "application/pdf" ? {} : { "Content-Security-Policy": "default-src 'none'; img-src 'self'; style-src 'unsafe-inline'; sandbox" }),
      }),
    });
  };

  try {
    if (verb === "s") {
      if (req.method !== "GET" && req.method !== "HEAD") return json(405, { code: "method" });
      const e = url.searchParams.get("e") ?? "";
      const s = url.searchParams.get("s") ?? "";
      const exp = /^\d{10}$/.test(e) ? Number(e) : 0;
      if (!exp || exp < Date.now() / 1000 || exp > Date.now() / 1000 + LINK_SECONDS + 60) return json(403, { code: "expired" });
      if (!/^[A-Za-z0-9_-]{43}$/.test(s) || !same(await sign(env.SITES_SECRET, `${key}|${exp}`), s)) {
        return json(403, { code: "bad_signature" });
      }
      return await serve(null);
    }
    const jwt = bearer(req);
    if (!jwt) return json(401, { code: "unauthorized" });
    if (verb === "link") {
      if (req.method !== "POST") return json(405, { code: "method" });
      await asCaller(env, jwt, "clinic_file_open", { p_key: key });
      const exp = Math.floor(Date.now() / 1000) + LINK_SECONDS;
      return json(200, { url: appOrigin + (await signedPath(env.SITES_SECRET, key, exp)), expires: exp });
    }
    if (req.method === "GET" || req.method === "HEAD") {
      const o = await asCaller<{ mime?: string }>(env, jwt, "clinic_file_open", { p_key: key });
      return await serve(typeof o?.mime === "string" ? o.mime : null);
    }
    if (req.method === "DELETE") {
      await asCaller(env, jwt, "clinic_file_remove", { p_key: key });
      await env.SITES.delete?.(R2_PREFIX + key);
      return json(200, { ok: true });
    }
    if (req.method !== "PUT") return json(405, { code: "method" });
    const isLogo = /\/logo\.(png|jpg)$/.test(key);
    const raw = await readBytes(req, isLogo ? LOGO_MAX_BYTES : FILE_MAX_BYTES);
    if (raw === null) return json(413, { code: "too_large" });
    if (raw.length === 0) return json(400, { code: "empty" });
    const expected = TYPE_OF_EXT[key.slice(key.lastIndexOf(".") + 1)];
    const type = sniffFile(raw);
    if (!type || type !== expected) return json(415, { code: "wrong_type" });
    let bytes = raw;
    if (type !== "application/pdf") {
      const clean = cleanImage(raw);
      if (typeof clean === "string") return json(415, { code: clean });
      bytes = clean.bytes;
    }
    const b = await asCaller<{ exists?: boolean }>(env, jwt, "clinic_file_begin", { p_key: key, p_bytes: bytes.length, p_mime: type });
    if (b?.exists) return json(200, { ok: true, exists: true, bytes: bytes.length });
    try {
      await env.SITES.put(R2_PREFIX + key, bytes, { httpMetadata: { contentType: type } });
    } catch {
      // Not stored: give the quota back (best effort) and let the app try again later.
      await asCaller(env, jwt, "clinic_file_remove", { p_key: key }).catch(() => {});
      return json(502, { code: "store_failed" });
    }
    return json(201, { ok: true, bytes: bytes.length });
  } catch (e) {
    if (e instanceof Refusal) return json(e.status, { code: e.code });
    return json(500, { code: "server_error" });
  }
}
