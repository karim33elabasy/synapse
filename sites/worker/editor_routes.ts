// The editor's routes on `<subdomain>.bondxtech.com` (spec 024 US5; contracts/worker-http.md "Editor").
//
//   POST /_admin/editor-session            member JWT {org_id, page?} → {url: "https://<sub>.<root>/_editor/?s=<link>[&page=<slug>]",
//                                          expires_in}; `page` (a page slug of the site, checked) opens the editor on it
//   GET  /_editor/?s=<link>[&page=<slug>]  one-time link → session cookie, 303 to /_editor/[?page=<slug>] (the link leaves
//                                          the URL)
//   GET  /_editor/  /_editor/assets/*      the editor (session required; no-store, noindex, strict CSP)
//   POST /_admin/editor-session/end        ends the session (cookie)
//   GET  /_admin/pages                     load: site, pages with drafts and revs, clinic data, media, limits
//   POST /_admin/pages                     add a page        {site_rev, kind, slug, title, draft?}
//   PUT  /_admin/pages/<id>                save a draft      {rev, draft, title?, slug?}
//   DELETE /_admin/pages/<id>?site_rev=N   retire a page
//   PUT  /_admin/pages/order               {site_rev, ids}
//   PUT  /_admin/theme                     {site_rev, theme}
//   GET  /_admin/media                     the site's images
//   POST /_admin/media/upload-url          {type, bytes} → {url, expires_in, max_bytes}   (cookie only)
//   PUT  /_admin/media/upload?t=…          the image bytes → {file, url, width, height, bytes, type}   (cookie only)
//   GET  /media/<32 hex>.<webp|jpg|png>    public file of the site (R2 `media/<subdomain>/<file>`)
//   GET  /_admin/consents                  the site's recorded consents (T040)
//   POST /_admin/consents                  record one {kind, subject_label, what, how} → the row
//   POST /_admin/ai                        AI draft / rewrite (US7): forwarded to the Edge Function `sites-ai` with the
//                                          Worker's secret and the session (cookie only; the app calls sites-ai itself)
//   GET  /_admin/ai/quota                  the clinic's AI allowance left
//   GET  /_admin/code-check                may this member add custom code here ({ok} or not_allowed / custom_code_off)
//
// `/_admin/pages…`, `/_admin/theme` and `GET /_admin/media` take either the editor cookie (+ `x-csrf`, same origin) or
// the member JWT (`Authorization: Bearer`, `org_id` in the body or the query, CORS for ADMIN_ORIGINS like the other
// admin routes). With the cookie the Worker calls `site_editor_call` (session → member, site and host checked in SQL);
// with the JWT it calls the member functions directly. SQL checks `sites.edit` either way.

import { CODE_MAX_BYTES, codeBytes, codeDoc, codeOrigin, DEFAULT_LANGUAGES, SECURITY_HEADERS, validateSite } from "../src/index.ts";
import type { SchemaError } from "../src/index.ts";
import { EDITOR_PAGE, isUuid, readLimited } from "./guards.ts";
import { cleanImage, MEDIA_EXT, MEDIA_FILE, MEDIA_MAX_BYTES, MEDIA_PUBLIC, MEDIA_TYPES, MEDIA_VARIANT } from "./media.ts";
import type { MediaType } from "./media.ts";
import { checkUpload, clearCookie, csrfFor, csrfOk, readCookie, sameSite, sessionCookie, signUpload, TOKEN } from "./session.ts";
import { photoSearch, photoUse } from "./photos.ts";
import { EDITOR_BUILD, EDITOR_FILES, EDITOR_HTML } from "../editor/dist/assets.ts";

interface R2Obj {
  body: ReadableStream;
  httpMetadata?: { contentType?: string };
}
export interface EditorEnv {
  SITES: {
    get(key: string): Promise<R2Obj | null>;
    put(key: string, value: string | Uint8Array | ArrayBuffer, opts?: Record<string, unknown>): Promise<unknown>;
  };
  SITES_KV: { get(key: string, opts: { type: "json"; cacheTtl?: number }): Promise<unknown> };
  ROOT_DOMAIN: string;
  SUPABASE_URL: string;
  SUPABASE_ANON_KEY: string;
  SITES_SECRET: string;
  ADMIN_ORIGINS?: string;
  /** Spec 026 gaps: Unsplash access key for the editor's photo search (Worker secret). */
  UNSPLASH_ACCESS_KEY?: string;
}

/** CSP of the editor page: own scripts (module chunks) and styles only (the editor sets inline style attributes for
 * positions), images from the site. */
export const EDITOR_CSP = "default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; " +
  "img-src 'self' data: blob: https://images.unsplash.com; font-src 'self' data:; connect-src 'self'; frame-src 'self' blob:; child-src 'self' blob:; " +
  "worker-src 'none'; manifest-src 'none'; form-action 'none'; base-uri 'none'; frame-ancestors 'none'";

/** The editor's CSP for a site: its custom code previews come from that site's code origin (spec 025). */
export const editorCsp = (label: string, root: string) =>
  EDITOR_CSP.replace("frame-src 'self' blob:", `frame-src 'self' blob: ${codeOrigin(label, root)}`);

const PRIVATE = { "cache-control": "no-store, no-transform", "X-Robots-Tag": "noindex, nofollow", "Referrer-Policy": "no-referrer" };

function hdrs(extra: Record<string, string>): Headers {
  const h = new Headers(SECURITY_HEADERS);
  h.set("Strict-Transport-Security", "max-age=31536000");
  for (const [k, v] of Object.entries(extra)) h.set(k, v);
  return h;
}

const jsonRes = (status: number, body: unknown, extra: Record<string, string> = {}) =>
  new Response(JSON.stringify(body), { status, headers: hdrs({ "content-type": "application/json", ...PRIVATE, ...extra }) });

function page(status: number, ar: string, en: string, extra: Record<string, string> = {}): Response {
  const body = `<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><meta name="viewport" ` +
    `content="width=device-width,initial-scale=1"><meta name="robots" content="noindex"><title>Synapse</title></head>` +
    `<body><main><h1>${ar}</h1><p lang="en" dir="ltr">${en}</p></main></body></html>`;
  return new Response(body, { status, headers: hdrs({ "content-type": "text/html; charset=utf-8", ...PRIVATE, ...extra }) });
}

const STATUS: Record<string, number> = {
  unauthorized: 401,
  not_allowed: 403,
  needs_site: 404,
  not_found: 404,
  version_conflict: 409,
  slug_taken: 409,
  slug_invalid: 422,
  slug_reserved: 422,
  invalid_value: 422,
  too_many: 422,
  quota: 422,
  limited: 429,
  // spec 025
  custom_code_off: 403,
  palette_locked: 409,
};

class Refusal extends Error {
  status: number;
  code: string;
  extra: Record<string, unknown>;
  constructor(status: number, code: string, extra: Record<string, unknown> = {}) {
    super(code);
    this.status = status;
    this.code = code;
    this.extra = extra;
  }
}

async function postgrest<T>(env: EditorEnv, fn: string, args: Record<string, unknown>, jwt: string | null): Promise<T> {
  const h: Record<string, string> = { apikey: env.SUPABASE_ANON_KEY, "content-type": "application/json" };
  if (jwt) h.authorization = `Bearer ${jwt}`;
  else h["x-sites-secret"] = env.SITES_SECRET; // the Worker functions check it (header, not body: kept out of logs)
  const r = await fetch(`${env.SUPABASE_URL}/rest/v1/rpc/${fn}`, { method: "POST", headers: h, body: JSON.stringify(args) });
  const data = await r.json().catch(() => null);
  if (r.ok) return data as T;
  const msg = (data && typeof data === "object" ? (data as { message?: string }).message : "") ?? "";
  if (jwt && (r.status === 401 || /jwt/i.test(msg))) throw new Refusal(401, "unauthorized");
  if (msg === "link_expired") throw new Refusal(403, "link_expired");
  if (msg in STATUS) throw new Refusal(STATUS[msg], msg);
  console.error(JSON.stringify({ at: "editor_rpc", fn, status: r.status, msg: String(msg).slice(0, 200) }));
  throw new Refusal(502, "server_error");
}

// ------------------------------------------------------------------------------------------------ session cache
// A valid session is remembered for 30 s per isolate so the page and its two assets cost one database check.
const seen = new Map<string, number>();
async function sessionValid(env: EditorEnv, host: string, token: string): Promise<boolean> {
  const t = seen.get(token);
  if (t && t > Date.now()) return true;
  try {
    await postgrest(env, "site_editor_call", { p_session: token, p_host: host, p_action: "check", p_args: {} }, null);
  } catch (e) {
    if (e instanceof Refusal && (e.status === 401 || e.status === 403 || e.status === 404)) return false;
    throw e;
  }
  if (seen.size > 2000) seen.clear();
  seen.set(token, Date.now() + 30_000);
  return true;
}

// ------------------------------------------------------------------------------------------------ validation
/** validateSite on one page draft (the site's languages are not known here: ar and en, the stricter set). */
export function checkPage(draft: unknown, title: unknown, slug: unknown): SchemaError[] {
  const site = { subdomain: "check", default_lang: "ar", extra_langs: ["en"] };
  // A v2 draft carrying the site header / footer is the home page's (SQL refuses them on any other page).
  const home = !!draft && typeof draft === "object" && ("header" in draft || "footer" in draft);
  const s = typeof slug === "string" ? slug : home ? "" : "page";
  const pg = { slug: s, kind: s === "" ? "home" : "page", title: title ?? {}, draft };
  const pages = s === "" ? [pg] : [{ slug: "", kind: "home", title: {}, draft: { v: 1, sections: [] } }, pg];
  const at = `pages[${pages.length - 1}]`;
  return validateSite(site, pages, DEFAULT_LANGUAGES).errors
    .filter((e) => e.path.startsWith(at + "."))
    .map((e) => ({ path: e.path.slice(at.length + 1), code: e.code }))
    .slice(0, 50);
}

function invalid(errors: SchemaError[]): never {
  throw new Refusal(422, "invalid_site", { errors, detail: errors.slice(0, 3).map((e) => `${e.path} ${e.code}`).join("; ") });
}

async function body(req: Request, max: number): Promise<Record<string, unknown>> {
  if (!(req.headers.get("content-type") ?? "").toLowerCase().startsWith("application/json")) {
    throw new Refusal(415, "invalid_value");
  }
  const raw = await readLimited(req, max);
  if (raw === null) throw new Refusal(413, "too_large");
  try {
    const v = JSON.parse(raw);
    if (v && typeof v === "object" && !Array.isArray(v)) return v as Record<string, unknown>;
  } catch { /* fall through */ }
  throw new Refusal(400, "invalid_value");
}

const int = (v: unknown) => (typeof v === "number" && Number.isInteger(v) && v > 0 && v < 2 ** 31 ? v : null);

// ------------------------------------------------------------------------------------------------ the editor page
function newHex(n: number): string {
  return Array.from(crypto.getRandomValues(new Uint8Array(n)), (x) => x.toString(16).padStart(2, "0")).join("");
}

async function serveEditor(req: Request, env: EditorEnv, host: string, path: string): Promise<Response> {
  if (req.method !== "GET" && req.method !== "HEAD") return page(405, "غير مسموح", "Not allowed.");
  const url = new URL(req.url);
  const link = url.searchParams.get("s");
  if (path === "/_editor" || (path === "/_editor/" && link !== null)) {
    if (link === null) return new Response(null, { status: 301, headers: hdrs({ location: "/_editor/", ...PRIVATE }) });
    if (!TOKEN.test(link)) return page(403, "الرابط غير صالح", "This link is not valid. Open the editor again from Synapse.");
    let r: { session?: string; max_age?: number; error?: string };
    try {
      r = await postgrest(env, "site_editor_open", { p_link: link, p_host: host }, null);
    } catch (e) {
      if (e instanceof Refusal && e.status < 500) {
        return page(403, "انتهت صلاحية الرابط", "This link was already used or is older than 2 minutes. Open the editor again from Synapse.");
      }
      throw e;
    }
    if (!r.session || !TOKEN.test(r.session)) {
      return page(403, "انتهت صلاحية الرابط", "This link was already used or is older than 2 minutes. Open the editor again from Synapse.");
    }
    // The page to open is kept through the redirect when it is a slug; the editor falls back to the home page when the
    // site has no such page.
    const pg = url.searchParams.get("page");
    const to = pg !== null && EDITOR_PAGE.test(pg) ? `/_editor/?page=${pg}` : "/_editor/";
    return new Response(null, {
      status: 303,
      headers: hdrs({ location: to, "set-cookie": sessionCookie(r.session, r.max_age ?? 14400), ...PRIVATE }),
    });
  }
  const token = readCookie(req.headers.get("cookie"));
  if (!token || !(await sessionValid(env, host, token))) {
    return page(401, "افتح المحرر من سينابس", "Open the editor from Synapse (the editor session is missing or has ended).", {
      "set-cookie": clearCookie(),
    });
  }
  const assetHeaders = (type: string) =>
    hdrs({ "content-type": type, "cache-control": "private, no-store", "X-Robots-Tag": "noindex", "x-editor-build": EDITOR_BUILD });
  if (path === "/_editor/") {
    const csrf = await csrfFor(env.SITES_SECRET, token);
    const html = EDITOR_HTML.replace("__CSRF__", csrf);
    return new Response(req.method === "HEAD" ? null : html, {
      headers: hdrs({ "content-type": "text/html; charset=utf-8", ...PRIVATE, "Content-Security-Policy": editorCsp(host.split(".")[0], env.ROOT_DOMAIN) }),
    });
  }
  // The entry, its lazily loaded chunks (code editor, AI, media library…) and the stylesheet; names are fixed by the build.
  const asset = /^\/_editor\/assets\/([a-zA-Z0-9_-]{1,40}\.(?:js|css))$/.exec(path)?.[1];
  if (asset && Object.hasOwn(EDITOR_FILES, asset)) {
    const f = EDITOR_FILES[asset];
    return new Response(req.method === "HEAD" ? null : f.body, { headers: assetHeaders(f.type) });
  }
  return page(404, "غير موجود", "Not found.");
}

// ------------------------------------------------------------------------------------------------ media (public)
declare const caches: { default: { match(r: Request): Promise<Response | undefined>; put(r: Request, res: Response): Promise<void>; delete(r: Request): Promise<boolean> } };

/**
 * `/media/<file>`: the site's image. `state` is the live pointer's state read by the caller (a site taken down serves
 * nothing). Files never change (random names), so the edge cache answers repeat loads without an R2 read.
 */
export async function serveMedia(req: Request, env: EditorEnv, label: string, path: string, state: string | null,
  waitUntil: (p: Promise<unknown>) => void = () => {}): Promise<Response | null> {
  const m = /^\/media\/([^/]+)$/.exec(path);
  if (!m || !MEDIA_PUBLIC.test(m[1]) || (req.method !== "GET" && req.method !== "HEAD")) return null;
  if (state === "taken_down") return null;
  const out = (body: ReadableStream | null, type: string, hit: boolean) =>
    new Response(req.method === "HEAD" ? null : body, {
      headers: hdrs({
        "content-type": type,
        "cache-control": "public, max-age=31536000, immutable",
        "Content-Security-Policy": "default-src 'none'; sandbox",
        "Content-Disposition": "inline",
        "x-sites-cache": hit ? "hit" : "miss",
      }),
    });
  const key = new Request(`https://${label}.${env.ROOT_DOMAIN}/__media/${m[1]}`);
  const hit = await caches.default.match(key);
  if (hit) {
    const type = hit.headers.get("content-type") ?? "";
    if ((MEDIA_TYPES as readonly string[]).includes(type)) return out(hit.body, type, true);
  }
  const obj = await env.SITES.get(`media/${label}/${m[1]}`);
  if (!obj) return null;
  const type = obj.httpMetadata?.contentType ?? "application/octet-stream";
  if (!(MEDIA_TYPES as readonly string[]).includes(type)) return null;
  const [a, b] = obj.body.tee();
  waitUntil(caches.default.put(key, new Response(b, { headers: { "content-type": type, "cache-control": "public, max-age=86400" } })));
  return out(a, type, false);
}

// ------------------------------------------------------------------------------------------------ admin API
type Caller =
  | { kind: "session"; token: string; cors: Record<string, string> }
  | { kind: "jwt"; jwt: string; org: string | null; cors: Record<string, string> };

const JWT_FN: Record<string, (org: string, a: Record<string, unknown>) => [string, Record<string, unknown>]> = {
  load: (o) => ["site_editor_load", { p_org: o }],
  page_save: (o, a) => ["site_page_save", { p_org: o, p_page: a.page, p_rev: a.rev, p_draft: a.draft, p_title: a.title ?? null, p_slug: a.slug ?? null }],
  page_add: (o, a) => ["site_page_add", { p_org: o, p_site_rev: a.site_rev, p_kind: a.kind, p_slug: a.slug, p_title: a.title ?? {}, p_draft: a.draft ?? null }],
  page_delete: (o, a) => ["site_page_delete", { p_org: o, p_page: a.page, p_site_rev: a.site_rev }],
  pages_order: (o, a) => ["site_pages_order", { p_org: o, p_site_rev: a.site_rev, p_ids: a.ids }],
  theme_save: (o, a) => ["site_theme_save", { p_org: o, p_site_rev: a.site_rev, p_theme: a.theme }],
  media_list: (o) => ["site_media_list", { p_org: o }],
  consent_list: (o) => ["site_consent_list", { p_org: o }],
  // Spec 026 gaps: doctors' website profiles and the clinic's proof data (member functions, sites.edit / sites.view).
  profiles_list: (o) => ["site_doctor_profiles_list", { p_org: o }],
  profile_save: (o, a) => ["site_doctor_profile_save", { p_org: o, p_doctor: a.doctor, p_profile: a.profile }],
  proof_get: (o) => ["site_proof_get", { p_org: o }],
  proof_save: (o, a) => ["site_proof_save", { p_org: o, p_proof: a.proof }],
  consent_add: (o, a) => ["site_consent_add", { p_org: o, p_kind: a.kind, p_label: a.subject_label, p_what: a.what, p_how: a.how }],
};

/** Actions served by SQL `site_editor_more` for an editor session (same session checks as site_editor_call). */
const MORE_ACTIONS = new Set(["consent_list", "consent_add", "block_list", "block_save", "block_delete", "library_list", "media_update", "code_check", "storage_usage"]);
/** Phase C actions served by SQL `site_editor_c` (media delete / folders / variants, history). */
const C_ACTIONS = new Set(["media_delete", "media_folder", "media_move", "media_variant_add", "media_derive",
  "history_list", "history_save", "history_get", "version_get"]);

/** Spec 026 gaps actions served by SQL `site_editor_gaps` (doctor profiles, proof data). */
const GAPS_ACTIONS = new Set(["profiles_list", "profile_save", "proof_get", "proof_save"]);

async function call<T>(env: EditorEnv, host: string, c: Caller, action: string, args: Record<string, unknown>): Promise<T> {
  if (c.kind === "session") {
    const fn = GAPS_ACTIONS.has(action) ? "site_editor_gaps" : C_ACTIONS.has(action) ? "site_editor_c" : MORE_ACTIONS.has(action) ? "site_editor_more" : "site_editor_call";
    return postgrest<T>(env, fn, { p_session: c.token, p_host: host, p_action: action, p_args: args }, null);
  }
  const f = JWT_FN[action];
  if (!f) throw new Refusal(401, "unauthorized"); // uploads: editor session only
  if (!c.org) throw new Refusal(400, "invalid_value");
  const [fn, a] = f(c.org, args);
  return postgrest<T>(env, fn, a, c.jwt);
}

async function caller(req: Request, env: EditorEnv, host: string, org: string | null): Promise<Caller> {
  const auth = req.headers.get("authorization");
  if (auth) {
    const jwt = /^Bearer ([A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+)$/.exec(auth)?.[1];
    if (!jwt || jwt.length > 4096) throw new Refusal(401, "unauthorized");
    const origin = req.headers.get("origin");
    const allowed = (env.ADMIN_ORIGINS ?? "").split(",").map((s) => s.trim()).filter(Boolean);
    if (origin && !allowed.includes(origin)) throw new Refusal(403, "origin");
    const cors: Record<string, string> = origin ? { "access-control-allow-origin": origin, vary: "Origin" } : {};
    return { kind: "jwt", jwt, org, cors };
  }
  const token = readCookie(req.headers.get("cookie"));
  if (!token) throw new Refusal(401, "unauthorized");
  if (!sameSite(req, host)) throw new Refusal(403, "origin");
  if (!(await csrfOk(env.SITES_SECRET, token, req.headers.get("x-csrf")))) throw new Refusal(403, "csrf");
  return { kind: "session", token, cors: {} };
}

async function adminApi(req: Request, env: EditorEnv, host: string, label: string, path: string): Promise<Response> {
  const url = new URL(req.url);
  const m = req.method;
  let cors: Record<string, string> = {};
  try {
    if (path === "/_admin/editor-session/end" && m === "POST") {
      const token = readCookie(req.headers.get("cookie"));
      if (token && sameSite(req, host) && (await csrfOk(env.SITES_SECRET, token, req.headers.get("x-csrf")))) {
        seen.delete(token);
        await postgrest(env, "site_editor_call", { p_session: token, p_host: host, p_action: "end", p_args: {} }, null).catch(() => null);
      }
      return jsonRes(200, { ok: true }, { "set-cookie": clearCookie() });
    }

    // Uploads: the bytes go to a signed, short-lived URL bound to this session; never with a JWT.
    if (path === "/_admin/media/upload" && m === "PUT") {
      const token = readCookie(req.headers.get("cookie"));
      if (!token) throw new Refusal(401, "unauthorized");
      if (!sameSite(req, host) || !(await csrfOk(env.SITES_SECRET, token, req.headers.get("x-csrf")))) throw new Refusal(403, "csrf");
      const g = await checkUpload(env.SITES_SECRET, token, label, url.searchParams.get("t") ?? "");
      if (!g) throw new Refusal(403, "upload_expired");
      const declared = Number(req.headers.get("content-length") ?? "0");
      if (declared > g.max || declared > MEDIA_MAX_BYTES) throw new Refusal(413, "too_large");
      const buf = await readBytes(req, Math.min(g.max, MEDIA_MAX_BYTES));
      if (!buf) throw new Refusal(413, "too_large");
      const img = cleanImage(buf);
      if (typeof img === "string") throw new Refusal(img === "too_large" ? 413 : 415, img);
      if (img.type !== g.type || !g.file.endsWith("." + MEDIA_EXT[img.type])) throw new Refusal(415, "type_mismatch");
      const variant = MEDIA_VARIANT.exec(g.file);
      if (variant) {
        // A size variant of a picture already stored (`of` names it; same 32 hex): WebP, at most that width.
        const of = url.searchParams.get("of") ?? "";
        if (!MEDIA_FILE.test(of) || !of.startsWith(variant[1] + ".") || img.width > Number(variant[2])) throw new Refusal(400, "invalid_value");
        const cv: Caller = { kind: "session", token, cors: {} };
        const vr = await call(env, host, cv, "media_variant_add", { file: of, w: Number(variant[2]), bytes: img.bytes.length, width: img.width, height: img.height });
        await env.SITES.put(`media/${label}/${g.file}`, img.bytes, {
          httpMetadata: { contentType: img.type, cacheControl: "public, max-age=31536000, immutable" },
          customMetadata: { slug: label, of },
        });
        return jsonRes(201, vr);
      }
      const digest = Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256", img.bytes)), (x) => x.toString(16).padStart(2, "0")).join("");
      const c: Caller = { kind: "session", token, cors: {} };
      await call(env, host, c, "media_quota", { bytes: img.bytes.length });
      await env.SITES.put(`media/${label}/${g.file}`, img.bytes, {
        httpMetadata: { contentType: img.type, cacheControl: "public, max-age=31536000, immutable" },
        customMetadata: { slug: label, sha256: digest },
      });
      const r = await call(env, host, c, "media_add", {
        file: g.file, type: img.type, bytes: img.bytes.length, width: img.width, height: img.height, sha256: digest,
      });
      return jsonRes(201, r);
    }

    const org = url.searchParams.get("org_id");
    if (req.method === "OPTIONS") {
      const origin = req.headers.get("origin");
      const allowed = (env.ADMIN_ORIGINS ?? "").split(",").map((s) => s.trim()).filter(Boolean);
      if (!origin || !allowed.includes(origin)) return new Response(null, { status: 404 });
      return new Response(null, {
        status: 204,
        headers: hdrs({
          "access-control-allow-origin": origin,
          vary: "Origin",
          "access-control-allow-methods": "GET, POST, PUT, DELETE",
          "access-control-allow-headers": "authorization, content-type",
          "access-control-max-age": "600",
        }),
      });
    }
    if (!req.headers.get("authorization") && !readCookie(req.headers.get("cookie"))) throw new Refusal(401, "unauthorized");
    const readBody = m === "POST" || m === "PUT";
    // (PATCH /_admin/media/<file> reads its own small body below.)
    const b = readBody ? await body(req, 220_000) : {};
    const orgId = typeof b.org_id === "string" ? b.org_id : org;
    const c = await caller(req, env, host, orgId && isUuid(orgId) ? orgId : null);
    cors = c.cors;
    const pageId = /^\/_admin\/pages\/([0-9a-f-]{36})$/.exec(path)?.[1];

    if (path === "/_admin/pages" && m === "GET") return jsonRes(200, await call(env, host, c, "load", {}), cors);
    if (path === "/_admin/media" && m === "GET") return jsonRes(200, await call(env, host, c, "media_list", {}), cors);
    if ((path === "/_admin/ai" && m === "POST") || (path === "/_admin/ai/quota" && m === "GET")) {
      if (c.kind !== "session") throw new Refusal(401, "unauthorized");
      const keep = ["action", "kind", "prompt", "mode", "from", "to", "section", "image"];
      const payload = path === "/_admin/ai" ? Object.fromEntries(Object.entries(b).filter(([k]) => keep.includes(k))) : { action: "quota" };
      const text = JSON.stringify(payload);
      if (text.length > 16_000) throw new Refusal(413, "too_large");
      const r = await fetch(`${env.SUPABASE_URL}/functions/v1/sites-ai`, {
        method: "POST",
        headers: { "content-type": "application/json", "x-sites-secret": env.SITES_SECRET, "x-editor-session": c.token, "x-site-host": host },
        body: text,
      });
      const data = await r.json().catch(() => ({ code: "server_error" }));
      return jsonRes(r.status >= 200 && r.status < 600 ? r.status : 502, data && typeof data === "object" ? data : { code: "server_error" });
    }
    if (path === "/_admin/consents" && m === "GET") return jsonRes(200, await call(env, host, c, "consent_list", {}), cors);
    // Spec 026 gaps: the doctors' website profiles and the clinic's proof data.
    if (path === "/_admin/profiles" && m === "GET") return jsonRes(200, await call(env, host, c, "profiles_list", {}), cors);
    const docId = /^\/_admin\/profiles\/([0-9a-f-]{36})$/.exec(path)?.[1];
    if (docId && m === "PUT") {
      if (!b.profile || typeof b.profile !== "object" || Array.isArray(b.profile)) throw new Refusal(400, "invalid_value");
      return jsonRes(200, await call(env, host, c, "profile_save", { doctor: docId, profile: b.profile }), cors);
    }
    if (path === "/_admin/proof" && m === "GET") return jsonRes(200, await call(env, host, c, "proof_get", {}), cors);
    if (path === "/_admin/proof" && m === "PUT") {
      if (!b.proof || typeof b.proof !== "object" || Array.isArray(b.proof)) throw new Refusal(400, "invalid_value");
      return jsonRes(200, await call(env, host, c, "proof_save", { proof: b.proof }), cors);
    }
    // Spec 026 gaps: photo search (editor session only; the session is checked against the database first).
    if (path === "/_admin/photos/search" || path === "/_admin/photos/use") {
      if (c.kind !== "session" || !(await sessionValid(env, host, c.token))) throw new Refusal(401, "unauthorized");
      const pending: Promise<unknown>[] = [];
      const wait = (p: Promise<unknown>) => void pending.push(p.catch(() => null));
      let out: { status: number; data: Record<string, unknown> } | null = null;
      if (path === "/_admin/photos/search" && m === "GET") out = await photoSearch(env, host, url.searchParams, wait);
      if (path === "/_admin/photos/use" && m === "POST") out = await photoUse(env, b.id);
      await Promise.all(pending);
      if (out) return jsonRes(out.status, out.data);
    }
    // Spec 025 (editor session): saved blocks, the section library, media details, storage, custom code preview.
    if (path.startsWith("/_admin/blocks") || path === "/_admin/library" || path === "/_admin/storage" || path === "/_admin/code-preview" ||
      path === "/_admin/code-check" || (path.startsWith("/_admin/media/") && m === "PATCH")) {
      if (c.kind !== "session") throw new Refusal(401, "unauthorized");
      // May this member add custom code here (permission and the platform switch)? The editor hides the element if not.
      if (path === "/_admin/code-check" && m === "GET") return jsonRes(200, await call(env, host, c, "code_check", {}));
      if (path === "/_admin/library" && m === "GET") return jsonRes(200, await call(env, host, c, "library_list", {}));
      if (path === "/_admin/storage" && m === "GET") return jsonRes(200, await call(env, host, c, "storage_usage", {}));
      if (path === "/_admin/blocks" && m === "GET") return jsonRes(200, await call(env, host, c, "block_list", {}));
      if (path === "/_admin/blocks" && m === "POST") {
        const kind = b.kind === "row" ? "row" : b.kind === "section" ? "section" : null;
        if (!kind || typeof b.name !== "string" || (b.id !== undefined && !isUuid(b.id))) throw new Refusal(400, "invalid_value");
        // The block is checked as a page that holds it (the same validateSite as every draft).
        const sec = kind === "section" ? b.node : { id: "blk0wrap", type: "section", children: [b.node] };
        const errs = checkPage({ schema: 2, sections: [sec] }, {}, "page");
        if (errs.length) invalid(errs);
        return jsonRes(200, await call(env, host, c, "block_save", { id: b.id ?? null, name: b.name, kind, node: b.node }));
      }
      const blockId = /^\/_admin\/blocks\/([0-9a-f-]{36})$/.exec(path)?.[1];
      if (blockId && m === "DELETE") return jsonRes(200, await call(env, host, c, "block_delete", { id: blockId }));
      const mediaFile = /^\/_admin\/media\/([0-9a-f]{32}\.(?:webp|jpg|png))$/.exec(path)?.[1];
      if (mediaFile && m === "PATCH") {
        const pb = await body(req, 4096);
        return jsonRes(200, await call(env, host, c, "media_update", { file: mediaFile, alt: pb.alt ?? {}, fx: pb.fx ?? 50, fy: pb.fy ?? 50, folder: pb.folder ?? "" }));
      }
      if (path === "/_admin/code-preview" && m === "POST") {
        // Live preview of custom code on the site's code origin (1 hour), for members who may save it.
        const props = { html: b.html, css: b.css, js: b.js };
        if (!["html", "css", "js"].every((k) => (props as Record<string, unknown>)[k] === undefined || typeof (props as Record<string, unknown>)[k] === "string")) {
          throw new Refusal(400, "invalid_value");
        }
        if (codeBytes(props) > CODE_MAX_BYTES) throw new Refusal(413, "too_large");
        await call(env, host, c, "code_check", {});
        const token = newHex(16);
        const file = `p-${newHex(4)}.html`;
        await env.SITES.put(`previews/${token}/_code/${file}`, codeDoc(props), {
          httpMetadata: { contentType: "text/html; charset=utf-8" }, customMetadata: { slug: label },
        });
        return jsonRes(200, { url: `${codeOrigin(label, env.ROOT_DOMAIN)}/_preview/${token}/${file}`, expires_in: 3600 });
      }
      throw new Refusal(404, "not_found");
    }
    // Phase C (editor session): delete unused pictures (bulk), folders, move, crop / rotate origin.
    if (path.startsWith("/_admin/media/") && ["/_admin/media/delete", "/_admin/media/folders", "/_admin/media/move", "/_admin/media/derive"].includes(path) ||
      (path.startsWith("/_admin/media/") && m === "DELETE")) {
      if (c.kind !== "session") throw new Refusal(401, "unauthorized");
      const one = /^\/_admin\/media\/([0-9a-f]{32}\.(?:webp|jpg|png))$/.exec(path)?.[1];
      if ((path === "/_admin/media/delete" && m === "POST") || (one && m === "DELETE")) {
        const files = one ? [one] : b.files;
        if (!Array.isArray(files) || !files.length || files.length > 100 || !files.every((f) => typeof f === "string" && MEDIA_FILE.test(f))) {
          throw new Refusal(400, "invalid_value");
        }
        const r = await call<{ deleted: { file: string; keys: string[] }[]; refused: unknown[]; missing: string[]; storage: unknown }>(env, host, c, "media_delete", { files });
        // The rows are marked deleted (quota freed); the R2 objects of this site go now, the edge copies within a day.
        const keys = r.deleted.flatMap((d) => d.keys).filter((k) => typeof k === "string" && k.startsWith(`media/${label}/`) && MEDIA_PUBLIC.test(k.slice(`media/${label}/`.length)));
        for (let i = 0; i < keys.length; i += 100) await env.SITES.delete(keys.slice(i, i + 100));
        await Promise.all(keys.map((k) => caches.default.delete(new Request(`https://${label}.${env.ROOT_DOMAIN}/__media/${k.slice(`media/${label}/`.length)}`)).catch(() => false)));
        return jsonRes(one && r.refused.length ? 409 : 200, one && r.refused.length ? { code: "media_in_use", ...r } : r);
      }
      if (path === "/_admin/media/folders" && (m === "GET" || m === "POST")) {
        const op = m === "GET" ? "list" : b.op;
        if (!["list", "create", "rename", "remove"].includes(op as string)) throw new Refusal(400, "invalid_value");
        return jsonRes(200, await call(env, host, c, "media_folder", { op, name: b.name ?? "", to: b.to ?? "" }));
      }
      if (path === "/_admin/media/move" && m === "POST") {
        if (!Array.isArray(b.files) || !b.files.every((f) => typeof f === "string" && MEDIA_FILE.test(f)) || typeof b.folder !== "string") throw new Refusal(400, "invalid_value");
        return jsonRes(200, await call(env, host, c, "media_move", { files: b.files, folder: b.folder }));
      }
      if (path === "/_admin/media/derive" && m === "POST") {
        if (typeof b.file !== "string" || !MEDIA_FILE.test(b.file) || typeof b.from !== "string" || !MEDIA_FILE.test(b.from)) throw new Refusal(400, "invalid_value");
        return jsonRes(200, await call(env, host, c, "media_derive", { file: b.file, from: b.from }));
      }
      throw new Refusal(404, "not_found");
    }
    // Phase D (T304): version history of the open page (editor session).
    if (path === "/_admin/history" || path.startsWith("/_admin/history/") || path.startsWith("/_admin/versions/")) {
      if (c.kind !== "session") throw new Refusal(401, "unauthorized");
      if (path === "/_admin/history" && m === "GET") {
        const pg = url.searchParams.get("page") ?? "";
        if (!isUuid(pg)) throw new Refusal(400, "invalid_value");
        return jsonRes(200, await call(env, host, c, "history_list", { page: pg }));
      }
      if (path === "/_admin/history" && m === "POST") {
        if (!isUuid(b.page) || (b.kind !== "auto" && b.kind !== "checkpoint") || (b.name !== undefined && (typeof b.name !== "string" || b.name.length > 60))) {
          throw new Refusal(400, "invalid_value");
        }
        return jsonRes(200, await call(env, host, c, "history_save", { page: b.page, kind: b.kind, name: b.name ?? "" }));
      }
      const hid = /^\/_admin\/history\/([0-9a-f-]{36})$/.exec(path)?.[1];
      if (hid && m === "GET") return jsonRes(200, await call(env, host, c, "history_get", { id: hid }));
      const vn = /^\/_admin\/versions\/(\d{1,6})$/.exec(path)?.[1];
      if (vn && m === "GET") {
        const slug = url.searchParams.get("slug") ?? "";
        if (!/^[a-z0-9-]{0,40}$/.test(slug)) throw new Refusal(400, "invalid_value");
        return jsonRes(200, await call(env, host, c, "version_get", { number: Number(vn), slug }));
      }
      throw new Refusal(404, "not_found");
    }
    if (path === "/_admin/consents" && m === "POST") {
      const str = (v: unknown, n: number) => typeof v === "string" && v.length > 0 && v.length <= n;
      if (!str(b.kind, 20) || !str(b.subject_label, 40) || !str(b.what, 200) || !str(b.how, 20)) throw new Refusal(400, "invalid_value");
      return jsonRes(201, await call(env, host, c, "consent_add", { kind: b.kind, subject_label: b.subject_label, what: b.what, how: b.how }), cors);
    }
    if (path === "/_admin/pages" && m === "POST") {
      const draft = b.draft ?? { v: 1, sections: [] };
      const errs = checkPage(draft, b.title ?? {}, b.slug);
      if (errs.length) invalid(errs);
      if (!int(b.site_rev)) throw new Refusal(400, "invalid_value");
      return jsonRes(201, await call(env, host, c, "page_add", { site_rev: b.site_rev, kind: b.kind, slug: b.slug, title: b.title ?? {}, draft }), cors);
    }
    if (path === "/_admin/pages/order" && m === "PUT") {
      if (!int(b.site_rev) || !Array.isArray(b.ids) || b.ids.length > 40 || !b.ids.every(isUuid)) throw new Refusal(400, "invalid_value");
      return jsonRes(200, await call(env, host, c, "pages_order", { site_rev: b.site_rev, ids: b.ids }), cors);
    }
    if (pageId && m === "PUT") {
      if (!int(b.rev)) throw new Refusal(400, "invalid_value");
      const errs = checkPage(b.draft, b.title ?? {}, typeof b.slug === "string" ? b.slug : undefined);
      if (errs.length) invalid(errs);
      return jsonRes(200, await call(env, host, c, "page_save", {
        page: pageId, rev: b.rev, draft: b.draft, ...(b.title ? { title: b.title } : {}), ...(typeof b.slug === "string" ? { slug: b.slug } : {}),
      }), cors);
    }
    if (pageId && m === "DELETE") {
      const rev = Number(url.searchParams.get("site_rev"));
      if (!int(rev)) throw new Refusal(400, "invalid_value");
      return jsonRes(200, await call(env, host, c, "page_delete", { page: pageId, site_rev: rev }), cors);
    }
    if (path === "/_admin/theme" && m === "PUT") {
      if (!int(b.site_rev)) throw new Refusal(400, "invalid_value");
      const v = validateSite({ subdomain: "check", default_lang: "ar", extra_langs: [], theme: b.theme }, [
        { slug: "", kind: "home", title: {}, draft: { v: 1, sections: [] } },
      ]);
      if (!v.ok || !b.theme || typeof b.theme !== "object") invalid(v.errors.length ? v.errors : [{ path: "site.theme", code: "not_object" }]);
      return jsonRes(200, await call(env, host, c, "theme_save", { site_rev: b.site_rev, theme: b.theme }), cors);
    }
    if (path === "/_admin/media/upload-url" && m === "POST") {
      if (c.kind !== "session") throw new Refusal(401, "unauthorized");
      const type = b.type as MediaType;
      const bytes = int(b.bytes);
      if (!(MEDIA_TYPES as readonly string[]).includes(type) || !bytes) throw new Refusal(400, "invalid_value");
      if (bytes > MEDIA_MAX_BYTES) throw new Refusal(413, "too_large");
      await call(env, host, c, "media_quota", { bytes });
      // A size variant (T303): `{of, w}` → `<of's 32 hex>-<w>.webp`, recorded on the picture's row at upload.
      let file = `${newHex(16)}.${MEDIA_EXT[type]}`;
      if (b.of !== undefined || b.w !== undefined) {
        if (typeof b.of !== "string" || !MEDIA_FILE.test(b.of) || ![480, 960, 1600].includes(b.w as number) || type !== "image/webp") throw new Refusal(400, "invalid_value");
        file = `${b.of.slice(0, 32)}-${b.w}.webp`;
      }
      const exp = Date.now() + 5 * 60_000;
      const t = await signUpload(env.SITES_SECRET, c.token, label, { file, type, max: bytes, exp });
      const of = typeof b.of === "string" ? `&of=${b.of}` : "";
      return jsonRes(200, { url: `/_admin/media/upload?t=${t}${of}`, file, expires_in: 300, max_bytes: bytes });
    }
    return jsonRes(404, { code: "not_found" }, cors);
  } catch (e) {
    if (e instanceof Refusal) return jsonRes(e.status, { code: e.code, ...e.extra }, cors);
    console.error(JSON.stringify({ at: "editor_api", path, error: String((e as Error)?.message ?? e).slice(0, 300) }));
    return jsonRes(500, { code: "server_error" }, cors);
  }
}

async function readBytes(req: Request, max: number): Promise<Uint8Array | null> {
  if (!req.body) return new Uint8Array(0);
  const reader = req.body.getReader();
  const parts: Uint8Array[] = [];
  let n = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    n += value.byteLength;
    if (n > max) {
      await reader.cancel().catch(() => {});
      return null;
    }
    parts.push(value);
  }
  const out = new Uint8Array(n);
  let o = 0;
  for (const p of parts) {
    out.set(p, o);
    o += p.length;
  }
  return out;
}

// ------------------------------------------------------------------------------------------------ editor link
async function editorSession(req: Request, env: EditorEnv): Promise<Response> {
  const origin = req.headers.get("origin");
  const allowed = (env.ADMIN_ORIGINS ?? "").split(",").map((s) => s.trim()).filter(Boolean);
  const cors: Record<string, string> = origin && allowed.includes(origin) ? { "access-control-allow-origin": origin, vary: "Origin" } : {};
  try {
    if (req.method !== "POST") throw new Refusal(404, "not_found");
    if (origin && !cors["access-control-allow-origin"]) throw new Refusal(403, "origin");
    const auth = req.headers.get("authorization") ?? "";
    const jwt = /^Bearer ([A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+)$/.exec(auth)?.[1];
    if (!jwt || jwt.length > 4096) throw new Refusal(401, "unauthorized");
    const b = await body(req, 2048);
    if (!isUuid(b.org_id)) throw new Refusal(400, "invalid_value");
    // Optional page to open: a slug of one of the site's pages (home = absent or ""), checked with the member's own
    // rights (RLS: sites.view) before the link is made, so a refused page never spends a link.
    const page = b.page === undefined || b.page === null || b.page === "" ? null : b.page;
    if (page !== null) {
      if (typeof page !== "string" || !EDITOR_PAGE.test(page)) throw new Refusal(400, "invalid_value");
      if (!(await pageExists(env, jwt, b.org_id, page))) throw new Refusal(404, "page_not_found");
    }
    const r = await postgrest<{ token: string; subdomain: string; root_domain?: string; expires_in: number }>(
      env, "site_editor_link_create", { p_org: b.org_id }, jwt,
    );
    const root = r.root_domain || env.ROOT_DOMAIN;
    const url = `https://${r.subdomain}.${root}/_editor/?s=${r.token}` + (page !== null ? `&page=${page}` : "");
    return jsonRes(200, { url, expires_in: r.expires_in }, cors);
  } catch (e) {
    if (e instanceof Refusal) return jsonRes(e.status, { code: e.code }, cors);
    return jsonRes(500, { code: "server_error" }, cors);
  }
}


/** Whether the clinic's site (not deleted) has a live page with this slug, read with the member's JWT (RLS). */
async function pageExists(env: EditorEnv, jwt: string, org: string, slug: string): Promise<boolean> {
  const q = new URLSearchParams({
    select: "slug,sites!inner(id)",
    org_id: `eq.${org}`,
    slug: `eq.${slug}`,
    deleted_at: "is.null",
    "sites.deleted_at": "is.null",
    limit: "1",
  });
  const r = await fetch(`${env.SUPABASE_URL}/rest/v1/site_pages?${q}`, {
    headers: { apikey: env.SUPABASE_ANON_KEY, authorization: `Bearer ${jwt}`, accept: "application/json" },
  });
  if (r.status === 401) throw new Refusal(401, "unauthorized");
  if (!r.ok) throw new Refusal(502, "server_error");
  const rows = await r.json().catch(() => null);
  return Array.isArray(rows) && rows.length > 0;
}

/** Entry for every editor path; null when the path is not one of them. */
export async function editorRoutes(req: Request, env: EditorEnv, host: string, label: string, path: string): Promise<Response | null> {
  if (path === "/_editor" || path.startsWith("/_editor/")) {
    try {
      return await serveEditor(req, env, host, path);
    } catch {
      return page(500, "حدث خطأ", "Something went wrong. Try again.");
    }
  }
  if (path === "/_admin/editor-session") {
    if (req.method === "OPTIONS") return null; // handled by the shared admin preflight
    return editorSession(req, env);
  }
  if (path === "/_admin/editor-session/end" || path === "/_admin/pages" || path.startsWith("/_admin/pages/") ||
    path === "/_admin/theme" || path === "/_admin/media" || path.startsWith("/_admin/media/") || path === "/_admin/consents" ||
    path === "/_admin/ai" || path === "/_admin/ai/quota" || path.startsWith("/_admin/blocks") || path === "/_admin/library" ||
    path === "/_admin/storage" || path === "/_admin/code-preview" || path === "/_admin/code-check" ||
    path === "/_admin/history" || path.startsWith("/_admin/history/") || path.startsWith("/_admin/versions/") ||
    path === "/_admin/profiles" || path.startsWith("/_admin/profiles/") || path === "/_admin/proof" || path.startsWith("/_admin/photos/")) {
    return adminApi(req, env, host, label, path);
  }
  return null;
}
