// Worker `synapse-sites` (spec 024; contracts/worker-http.md; T016, T017, T024, T026, T030, T031).
//
// Serves `<subdomain>.bondxtech.com` from R2 (`sites/<slug>/<n>/…`) through the KV live pointer `site:<slug>`, takes
// the public form (`/_api/*`) and lets members preview / publish / roll back / unpublish (`/_admin/*`, member JWT
// forwarded to PostgREST so SQL checks the permission). The apex, `www` and reserved names answer 404 without
// touching KV or R2. A page view never reaches the database: the pointer is refreshed from `site_resolve` in the background, at most
// once a minute per site and data centre (cap, reopen and takedown reach the edge within about a minute).

import { codeHeaders, codeOrigin, CONTENT_TYPES, CSP, errorDetail, InvalidSiteError, keyHost, matchRedirect, META_PIXEL_ID, pageCsp, qrSvg, redirectTable, REDIRECTS_FILE, render, RENDERER_VERSION, SECURITY_HEADERS } from "../src/index.ts";
import type { RedirectTable } from "../src/index.ts";
import type { Language, Page, Site, SiteData } from "../src/index.ts";
import {
  ADMIN_CONSOLE,
  WEBAPP_PREFIX,
  isWebappHost,
  webappFile,
  CONSOLE_PREFIX,
  consoleCsp,
  BOOK_MAX_BYTES,
  BOT,
  checkBook,
  checkForm,
  codeLabel,
  consoleFile,
  inlineScriptHashes,
  codePath,
  crossSite,
  EDGE_FILE,
  FONT_FILE,
  FORM_MAX_BYTES,
  fileFor,
  isApexHost,
  isStaticHost,
  isUuid,
  langOf,
  pageSlug,
  qrRoute,
  qrTarget,
  readLimited,
  sameOrigin,
  sha256Hex,
  siteLabel,
  slotsQuery,
  firstFree,
  nextAnswer,
  splitPage,
  viewCapOver,
} from "./guards.ts";
import { editorRoutes, serveMedia } from "./editor_routes.ts";
import { FILES_PREFIX, filesRoute } from "./files.ts";
import { kbRoute } from "./kb.ts";
import { internalRoute, purgePending } from "./purge.ts";
import { customHostOk, DOMAIN_ROUTES, domainRoute, resolveCustom } from "./domains.ts";

// Minimal binding types (no @cloudflare/workers-types dependency; wrangler bundles without type checking).
interface R2Object {
  body: ReadableStream;
  uploaded: Date;
  httpMetadata?: { contentType?: string };
  customMetadata?: Record<string, string>;
}
interface R2Bucket {
  get(key: string): Promise<R2Object | null>;
  head(key: string): Promise<Omit<R2Object, "body"> | null>;
  put(key: string, value: string | Uint8Array | ArrayBuffer, opts?: Record<string, unknown>): Promise<unknown>;
  delete?(key: string | string[]): Promise<void>;
  list?(o: { prefix?: string; delimiter?: string; cursor?: string; limit?: number }): Promise<{
    objects: { key: string }[]; truncated: boolean; cursor?: string; delimitedPrefixes?: string[];
  }>;
}
interface KVNamespace {
  get(key: string, opts: { type: "json"; cacheTtl?: number }): Promise<unknown>;
  put(key: string, value: string): Promise<void>;
  delete(key: string): Promise<void>;
}
interface RateLimit {
  limit(o: { key: string }): Promise<{ success: boolean }>;
}
interface Ctx {
  waitUntil(p: Promise<unknown>): void;
}
interface Env {
  SITES: R2Bucket;
  SITES_KV: KVNamespace;
  FORM_LIMIT?: RateLimit;
  /** Per-IP limit of the cached reads (booking options / slots, QR, wa-code) across isolates of a data centre. */
  READ_LIMIT?: RateLimit;
  /** Per-IP limit of the clinic file routes (`/_files/*` on the app host; files.ts). */
  FILES_LIMIT?: RateLimit;
  ROOT_DOMAIN: string;
  SUPABASE_URL: string;
  SUPABASE_ANON_KEY: string;
  TURNSTILE_SITE_KEY: string;
  MIN_SECONDS?: string;
  ADMIN_ORIGINS?: string;
  UNSPLASH_ACCESS_KEY?: string;
  SITES_SECRET: string;
  TURNSTILE_SECRET: string;
  IP_SALT: string;
  /** Infra round: the secret platform-admin sends to `/_internal/*` (purge, orphans); unset = those routes answer 401. */
  PURGE_SECRET?: string;
}
declare const caches: { default: { match(r: Request): Promise<Response | undefined>; put(r: Request, res: Response): Promise<void> } };

/** The live pointer kept in KV (`site:<slug>`). */
interface Pointer {
  v: number | null;
  state: "draft" | "live" | "taken_down";
  form: "open" | "closed";
  langs: string[];
  /** US6: the Meta Pixel in force (its hosts join the page's CSP); absent = none. */
  px?: string | null;
  /** US6: page A slug → variant B slug of the live version (A / B split). */
  ab?: Record<string, string>;
  /** T070 F2: page views left this month under the view cap (rounded down by SQL); null / absent = no cap. */
  vl?: number | null;
  /** T070 F2: the month's views reached the cap (the site stays up; the form and booking close). */
  vo?: boolean;
  /** Infra round: the active custom domain the subdomain answers 301 to (owner toggle); absent = none. */
  cd?: string | null;
  at: number;
}

// `no-transform`: Cloudflare adds nothing to our pages (the Web Analytics beacon, email obfuscation, Rocket Loader would
// all inject scripts that the page's CSP blocks: one CSP violation per page load before this).
const HTML_CACHE = "public, max-age=60, s-maxage=86400, no-transform";
// Asset URLs are not fingerprinted by the renderer (`/assets/site.css`), so browsers keep them an hour, not a year.
const ASSET_CACHE = "public, max-age=3600, s-maxage=86400";
const EDGE_TTL = "public, max-age=86400";
const PREVIEW_TTL_MS = 60 * 60 * 1000;
const POINTER_CHECK_MS = 60 * 1000;
/** A pointer read from KV is kept in the isolate this long: a burst of page loads costs one KV read. */
const POINTER_MEMO_MS = 10 * 1000;

// ------------------------------------------------------------------------------------------------ responses
function headers(extra: Record<string, string> = {}): Headers {
  const h = new Headers(SECURITY_HEADERS);
  h.set("Strict-Transport-Security", "max-age=31536000");
  for (const [k, v] of Object.entries(extra)) h.set(k, v);
  return h;
}

const json = (status: number, body: unknown, extra: Record<string, string> = {}) =>
  new Response(JSON.stringify(body), {
    status,
    headers: headers({ "content-type": "application/json", "cache-control": "no-store", ...extra }),
  });

const notFound = () =>
  new Response("Not found\n", {
    status: 404,
    headers: headers({ "content-type": CONTENT_TYPES.txt, "cache-control": "no-store" }),
  });

/** Neutral page for a site with no live version or one taken down (`noindex`). */
function notAvailable(): Response {
  const body = `<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8">` +
    `<meta name="viewport" content="width=device-width,initial-scale=1"><meta name="robots" content="noindex">` +
    `<title>غير متاح</title></head><body><main><h1>الصفحة دي مش متاحة دلوقتي</h1>` +
    `<p lang="en" dir="ltr">This page is not available right now.</p></main></body></html>`;
  return new Response(body, {
    status: 404,
    headers: headers({ "content-type": CONTENT_TYPES.html, "cache-control": "public, max-age=60, no-transform", "X-Robots-Tag": "noindex" }),
  });
}

// ------------------------------------------------------------------------------------------------ sites-public
async function sitesPublic(env: Env, body: unknown): Promise<{ status: number; data: Record<string, unknown> }> {
  const r = await fetch(`${env.SUPABASE_URL}/functions/v1/sites-public`, {
    method: "POST",
    headers: { "content-type": "application/json", "x-sites-secret": env.SITES_SECRET },
    body: JSON.stringify(body),
  });
  const data = (await r.json().catch(() => ({}))) as Record<string, unknown>;
  return { status: r.status, data };
}

// ------------------------------------------------------------------------------------------------ pointer (T030)
const lastCheck = new Map<string, number>();
let missChecks = { minute: 0, n: 0 };

const pointerMemo = new Map<string, { p: Pointer | null; until: number }>();

async function readPointer(env: Env, label: string): Promise<Pointer | null> {
  const now = Date.now();
  const m = pointerMemo.get(label);
  if (m && m.until > now) return m.p;
  const raw = (await env.SITES_KV.get(`site:${label}`, { type: "json", cacheTtl: 60 })) as Pointer | null;
  const p = raw && typeof raw === "object" ? raw : null;
  if (pointerMemo.size > 5000) pointerMemo.clear();
  pointerMemo.set(label, { p, until: now + POINTER_MEMO_MS });
  return p;
}

async function writePointer(env: Env, label: string, p: Omit<Pointer, "at">): Promise<void> {
  const next = { ...p, at: Date.now() };
  await env.SITES_KV.put(`site:${label}`, JSON.stringify(next));
  pointerMemo.set(label, { p: next, until: Date.now() + POINTER_MEMO_MS });
}

async function deletePointer(env: Env, label: string): Promise<void> {
  await env.SITES_KV.delete(`site:${label}`);
  pointerMemo.set(label, { p: null, until: Date.now() + POINTER_MEMO_MS });
}

/** Background refresh from `site_resolve`, at most once a minute per site (isolate memory + edge cache marker). */
function maybeRefresh(env: Env, ctx: Ctx, host: string, label: string, current: Pointer | null): void {
  const now = Date.now();
  if ((lastCheck.get(label) ?? 0) > now - POINTER_CHECK_MS) return;
  lastCheck.set(label, now);
  if (lastCheck.size > 5000) lastCheck.clear();
  if (!current) {
    // Unknown names: a flood of random labels must not become a flood of database calls.
    const minute = Math.floor(now / 60000);
    if (missChecks.minute !== minute) missChecks = { minute, n: 0 };
    if (++missChecks.n > 30) return;
  }
  ctx.waitUntil((async () => {
    const marker = new Request(`https://${host}/__pointer_check`);
    if (await caches.default.match(marker)) return;
    await caches.default.put(marker, new Response("1", { headers: { "cache-control": "public, max-age=60" } }));
    const { status, data } = await sitesPublic(env, { action: "resolve", host });
    if (status !== 200) return;
    if (!data.site) {
      if (current) await deletePointer(env, label);
      return;
    }
    const next = pointerOf(data.site);
    const same = current && current.v === next.v && current.state === next.state && current.form === next.form &&
      current.langs.join() === next.langs.join() && (current.px ?? null) === next.px &&
      JSON.stringify(current.ab ?? {}) === JSON.stringify(next.ab) && (current.vl ?? null) === next.vl &&
      (current.vo ?? false) === next.vo && (current.cd ?? null) === next.cd;
    if (!same) await writePointer(env, label, next);
  })().catch(() => {}));
}

/** `site_resolve`'s answer → the pointer (px only as digits, ab only as slugs). */
function pointerOf(site: unknown): Omit<Pointer, "at"> & { px: string | null; ab: Record<string, string>; vl: number | null; vo: boolean; cd: string | null } {
  const s = (site ?? {}) as {
    state?: string; live_version?: number | null; form?: string; langs?: string[]; px?: unknown; ab?: unknown; vl?: unknown; vo?: unknown; cd?: unknown;
  };
  const ab: Record<string, string> = {};
  if (s.ab && typeof s.ab === "object" && !Array.isArray(s.ab)) {
    for (const [a, b] of Object.entries(s.ab as Record<string, unknown>)) {
      if (/^(|[a-z0-9-]{1,40})$/.test(a) && typeof b === "string" && /^[a-z0-9-]{1,40}$/.test(b)) ab[a] = b;
    }
  }
  return {
    v: typeof s.live_version === "number" ? s.live_version : null,
    state: (s.state ?? "draft") as Pointer["state"],
    form: (s.form === "open" ? "open" : "closed") as Pointer["form"],
    langs: Array.isArray(s.langs) ? s.langs.filter((x) => typeof x === "string") : ["ar"],
    px: typeof s.px === "string" && META_PIXEL_ID.test(s.px) ? s.px : null,
    ab,
    vl: typeof s.vl === "number" && Number.isFinite(s.vl) && s.vl >= 0 ? Math.floor(s.vl) : null,
    vo: s.vo === true,
    cd: typeof s.cd === "string" && customHostOk(s.cd) ? s.cd : null,
  };
}

// ------------------------------------------------------------------------------------------------ view cap (T070 F2)
// Page views this isolate counted since the pointer's `vl` last changed. Over the cap the site stays up (static pages,
// edge-cached); the form and booking close and `/media/*` is not served to obvious bots. SQL closes the form too at
// the next pointer refresh (site_resolve), so the cap holds across isolates within about a minute.
const localViews = new Map<string, { vl: number; n: number }>();

function noteView(label: string, p: Pointer): void {
  if (typeof p.vl !== "number") return;
  const m = localViews.get(label);
  if (!m || m.vl !== p.vl) {
    if (localViews.size > 5000) localViews.clear();
    localViews.set(label, { vl: p.vl, n: 1 });
  } else m.n++;
}

/** Whether the site is over its monthly view cap (pointer flag, or this isolate's own count since the pointer). */
function overViewCap(label: string, p: Pointer | null): boolean {
  if (!p) return false;
  const m = localViews.get(label);
  return viewCapOver(p.vo, p.vl, m && m.vl === p.vl ? m.n : 0);
}

/** After a publish or rollback: the full pointer from `site_resolve` (pixel, A / B), else the one the commit gave. */
async function pointerNow(env: Env, label: string, fallback: Omit<Pointer, "at">): Promise<void> {
  try {
    const { status, data } = await sitesPublic(env, { action: "resolve", host: `${label}.${env.ROOT_DOMAIN}` });
    if (status === 200 && data.site) {
      const next = pointerOf(data.site);
      if (next.v === fallback.v) return await writePointer(env, label, next);
    }
  } catch { /* the background refresh completes it within a minute */ }
  await writePointer(env, label, fallback);
}

// ------------------------------------------------------------------------------------------------ visits (T031)
type Counts = { visits: number; form_opens: number; wa_clicks: number; call_clicks: number };
const counts = new Map<string, Counts>();
let pending = 0;
let lastFlush = Date.now();

function count(env: Env, ctx: Ctx, host: string, page: string, kind: keyof Counts): void {
  const day = new Date().toISOString().slice(0, 10);
  const key = `${host}|${page}|${day}`;
  const c = counts.get(key) ?? { visits: 0, form_opens: 0, wa_clicks: 0, call_clicks: 0 };
  c[kind]++;
  counts.set(key, c);
  pending++;
  if (pending >= 50 || Date.now() - lastFlush >= 60_000) {
    const rows = [...counts].map(([k, v]) => {
      const [h, p, d] = k.split("|");
      return { host: h, page: p, day: d, ...v };
    });
    counts.clear();
    pending = 0;
    lastFlush = Date.now();
    ctx.waitUntil(sitesPublic(env, { action: "stats", rows: rows.slice(0, 500) }).catch(() => {}));
  }
}

const isPrefetch = (req: Request) =>
  /prefetch|prerender/i.test(req.headers.get("sec-purpose") ?? req.headers.get("purpose") ?? "");

// ------------------------------------------------------------------------------------------------ serving (T016)
async function fromStore(
  env: Env,
  ctx: Ctx,
  cacheKey: string,
  key: string,
  status: number,
): Promise<{ body: ReadableStream | null; type: string; status: number; hit: boolean; frames: string[] } | null> {
  const req = new Request(cacheKey);
  const hit = await caches.default.match(req);
  if (hit) {
    return { body: hit.body, type: hit.headers.get("content-type") ?? CONTENT_TYPES.txt, status, hit: true, frames: framesOf(hit.headers.get("x-syn-frames")) };
  }
  const obj = await env.SITES.get(key);
  if (!obj) return null;
  const type = obj.httpMetadata?.contentType ?? CONTENT_TYPES.txt;
  const frames = framesOf(obj.customMetadata?.frames);
  const [a, b] = obj.body.tee();
  ctx.waitUntil(caches.default.put(req, new Response(b, {
    headers: { "content-type": type, "cache-control": EDGE_TTL, ...(frames.length ? { "x-syn-frames": frames.join(",") } : {}) },
  })));
  return { body: a, type, status, hit: false, frames };
}

/** Spec 025: allow-listed frame keys of a page (R2 metadata written at publish); anything else is dropped. */
const FRAME_KEYS = ["youtube", "vimeo", "gmaps", "code", "unsplash"];
function framesOf(v: string | null | undefined): string[] {
  // Spec 030: `h:<host>` is the host of a free embed (checked again by keyHost), `ga` Google Analytics.
  return typeof v === "string" ? v.split(",").filter((k) => FRAME_KEYS.includes(k) || k === "ga" || keyHost(k) !== null) : [];
}

// ------------------------------------------------------------------------------------------------ redirects (infra round)
/** The live version's redirect table, read once per version and isolate (a version never changes). */
const redirectMemo = new Map<string, { t: RedirectTable; until: number }>();
async function redirectsOf(env: Env, label: string, v: number): Promise<RedirectTable> {
  const k = `${label}|${v}`;
  const m = redirectMemo.get(k);
  if (m && m.until > Date.now()) return m.t;
  let t: RedirectTable = new Map();
  try {
    const obj = await env.SITES.get(`sites/${label}/${v}/${REDIRECTS_FILE}`);
    if (obj) t = redirectTable(JSON.parse(await new Response(obj.body).text()));
  } catch { /* no table: no redirects */ }
  if (redirectMemo.size > 2000) redirectMemo.clear();
  redirectMemo.set(k, { t, until: Date.now() + 10 * 60_000 });
  return t;
}

/** A 301 / 302 of the owner's list. 301 kept an hour by browsers and the edge (the owner may still change it), 302 not. */
function redirectResponse(location: string, code: 301 | 302): Response {
  return new Response(null, {
    status: code,
    headers: headers({ location, "cache-control": code === 301 ? "public, max-age=3600" : "private, max-age=0, no-store", "X-Robots-Tag": "noindex" }),
  });
}

async function serveSite(req: Request, env: Env, ctx: Ctx, host: string, label: string, path: string, search = "", vhost = host): Promise<Response> {
  const p = await readPointer(env, label);
  maybeRefresh(env, ctx, host, label, p);
  if (!p || p.state !== "live" || p.v == null) return notAvailable();
  // Infra round: the site moved to its own domain (active at Cloudflare, owner toggle): the subdomain sends pages there.
  if (p.cd && vhost === host && customHostOk(p.cd)) return redirectResponse(`https://${p.cd}${path}${search}`, 301);
  // The owner's redirects come before any page (an old address of a page that still exists is moved too).
  const rd = matchRedirect(await redirectsOf(env, label, p.v), path, search);
  if (rd) return redirectResponse(rd.location, rd.code);
  const base = `sites/${label}/${p.v}/`;
  // Edge cache keyed by version: a publish or rollback moves the pointer, so old entries are never read again.
  const cacheBase = `https://${host}/__v${p.v}/`;
  const head = req.method === "HEAD";
  // US6 A / B: a visitor of a page under test keeps one variant (first-party cookie, `a` or `b`, nothing personal);
  // B's file is served at A's address. Such answers are private to the visitor.
  const split = splitPage(path, p.langs, p.ab, req.headers.get("cookie"), crypto.getRandomValues(new Uint32Array(1))[0] / 2 ** 32);
  if (split) path = split.path;
  const f = fileFor(path);
  let out = f && !f.redirect ? await fromStore(env, ctx, cacheBase + f.file, base + f.file, 200) : null;
  if (f?.redirect && !split && (await env.SITES.head(base + f.file))) {
    return new Response(null, { status: 301, headers: headers({ location: f.redirect, "cache-control": HTML_CACHE }) });
  }
  if (!out) {
    const lang = langOf(path, p.langs);
    const nf = (lang === p.langs[0] ? "" : lang + "/") + "404.html";
    out = await fromStore(env, ctx, cacheBase + nf, base + nf, 404);
    if (!out) return notFound();
  }
  const isHtml = out.type.startsWith("text/html");
  if (isHtml && out.status === 200 && req.method === "GET" && !isPrefetch(req) && !BOT.test(req.headers.get("user-agent") ?? "")) {
    const slug = pageSlug(path, p.langs);
    if (slug !== null) {
      count(env, ctx, host, slug, "visits"); // B's own slug when B was served: visits per variant
      noteView(label, p);
    }
  }
  // `x-sites-cache`: whether the edge cache answered (hit) or R2 did (miss); nothing else about the request.
  const extra: Record<string, string> = {
    "content-type": out.type,
    "cache-control": isHtml ? HTML_CACHE : ASSET_CACHE,
    "x-sites-cache": out.hit ? "hit" : "miss",
  };
  // US6: Meta's hosts join the policy only on a site whose pixel is in force (and only for pages; px.js is ours).
  // Spec 025: the allow-listed frame hosts the page's embeds use, and the site's own code origin for custom code.
  if (isHtml) {
    const px = !!(p.px && META_PIXEL_ID.test(p.px));
    if (px || out.frames.length) extra["Content-Security-Policy"] = pageCsp(CSP, out.frames, px, codeOrigin(label, env.ROOT_DOMAIN));
  }
  if (split) {
    extra["cache-control"] = "private, max-age=0, no-transform";
    extra["vary"] = "Cookie";
    if (split.setCookie) extra["set-cookie"] = split.setCookie;
  }
  return new Response(head ? null : out.body, { status: out.status, headers: headers(extra) });
}

// ------------------------------------------------------------------------------------------------ QR codes (US6)
/**
 * `/q/<code>`: a paper campaign's short link → 302 to its page with `utm_source=qr&utm_campaign=<code>`, one scan
 * counted (crawlers are redirected but not counted); `/q/<code>.svg`: the QR image of that link, drawn here. Unknown
 * codes and sites that are not live: 404.
 */
async function serveQr(req: Request, env: Env, ctx: Ctx, host: string, label: string, q: { code: string; svg: boolean }, apiHost = host): Promise<Response> {
  if (req.method !== "GET" && req.method !== "HEAD") return notFound();
  const p = await readPointer(env, label);
  maybeRefresh(env, ctx, apiHost, label, p);
  if (!p || p.state !== "live" || p.v == null) return notFound();
  const ip = req.headers.get("cf-connecting-ip") ?? "";
  const ipKey = (await sha256Hex(`${env.IP_SALT}|${ip}`)).slice(0, 32);
  if (q.svg) {
    // Drawn once per code and data centre (the image is the same for everyone); a flood of codes is limited per IP.
    const key = new Request(`https://${host}/__qr/${q.code}.svg`);
    let svg = await caches.default.match(key).then((r) => (r ? r.text() : null));
    if (svg === null) {
      if (await readsOver(env, "qr|" + ipKey, 30)) return json(429, { code: "limited" });
      svg = qrSvg(`https://${host}/q/${q.code}`);
      ctx.waitUntil(caches.default.put(key, new Response(svg, { headers: { "content-type": "image/svg+xml", "cache-control": EDGE_TTL } })));
    }
    return new Response(req.method === "HEAD" ? null : svg, {
      headers: headers({ "content-type": "image/svg+xml", "cache-control": "public, max-age=86400",
        "Content-Security-Policy": "default-src 'none'; style-src 'unsafe-inline'; sandbox" }),
    });
  }
  if (await readsOver(env, "qr|" + ipKey, 30)) return json(429, { code: "limited" });
  const bot = BOT.test(req.headers.get("user-agent") ?? "") || isPrefetch(req);
  const { status, data } = await sitesPublic(env, { action: "qr", host: apiHost, code: q.code, count: !bot && req.method === "GET" });
  if (status !== 200) return json(502, { code: "error" });
  const hit = data.hit as { path?: unknown; campaign?: unknown } | null;
  if (!hit || typeof hit.path !== "string") return notFound();
  const to = qrTarget(hit.path, typeof hit.campaign === "string" ? hit.campaign : null);
  return new Response(null, { status: 302, headers: headers({ location: to, "cache-control": "no-store", "X-Robots-Tag": "noindex" }) });
}

async function servePreview(env: Env, label: string, rest: string): Promise<Response> {
  const m = /^\/_preview\/([0-9a-f]{32})(\/.*)?$/.exec(rest);
  if (!m) return notFound();
  // A site taken down by the platform shows nothing, previews included (SEC-029).
  if ((await readPointer(env, label))?.state === "taken_down") return notFound();
  if (!m[2]) return new Response(null, { status: 301, headers: headers({ location: `/_preview/${m[1]}/` }) });
  const f = fileFor(m[2]);
  // Custom code documents are served by the code origin only, never on the site's own origin (spec 025).
  if (!f || f.redirect || f.file.startsWith("_code/")) return notFound();
  const obj = await env.SITES.get(`previews/${m[1]}/${f.file}`);
  if (!obj || obj.customMetadata?.slug !== label || Date.now() - obj.uploaded.getTime() > PREVIEW_TTL_MS) {
    return notFound();
  }
  const type = obj.httpMetadata?.contentType ?? CONTENT_TYPES.txt;
  const frames = framesOf(obj.customMetadata?.frames);
  return new Response(obj.body, {
    headers: headers({
      "content-type": type,
      "cache-control": "no-store",
      "X-Robots-Tag": "noindex",
      ...(type.startsWith("text/html") && frames.length ? { "Content-Security-Policy": pageCsp(CSP, frames, false, codeOrigin(label, env.ROOT_DOMAIN)) } : {}),
    }),
  });
}

// ------------------------------------------------------------------------------------------------ public API (T024, T026)
const memLimit = new Map<string, number[]>();

async function ipLimited(env: Env, ipHash: string): Promise<boolean> {
  if (env.FORM_LIMIT) return !(await env.FORM_LIMIT.limit({ key: ipHash })).success;
  const now = Date.now();
  const hits = (memLimit.get(ipHash) ?? []).filter((t) => t > now - 60_000);
  hits.push(now);
  memLimit.set(ipHash, hits);
  if (memLimit.size > 10000) memLimit.clear();
  return hits.length > 5;
}

async function turnstileOk(env: Env, token: string, ip: string, host: string): Promise<boolean> {
  const form = new FormData();
  form.append("secret", env.TURNSTILE_SECRET);
  form.append("response", token);
  if (ip) form.append("remoteip", ip);
  const r = await fetch("https://challenges.cloudflare.com/turnstile/v0/siteverify", { method: "POST", body: form });
  const d = (await r.json().catch(() => ({}))) as { success?: boolean; hostname?: string };
  return d.success === true && (d.hostname === undefined || d.hostname === host);
}

async function apiState(req: Request, env: Env, ctx: Ctx, host: string, label: string, vhost = host): Promise<Response> {
  if (req.method !== "GET") return notFound();
  const p = await readPointer(env, label);
  maybeRefresh(env, ctx, host, label, p);
  const open = !!p && p.state === "live" && p.form === "open" && !overViewCap(label, p);
  if (open && !BOT.test(req.headers.get("user-agent") ?? "")) {
    try {
      const ref = new URL(req.headers.get("referer") ?? "");
      const slug = ref.hostname === vhost ? pageSlug(ref.pathname, p!.langs) : null;
      if (slug !== null) count(env, ctx, host, slug, "form_opens");
    } catch { /* no referer */ }
  }
  return json(200, { form: open ? "open" : "closed", turnstile: env.TURNSTILE_SITE_KEY });
}

/**
 * Spec 030: `POST /_api/click?k=wa|call` (a beacon from the page): a tap on the WhatsApp or the call button, counted per
 * page and day without anything personal. A chat that follows carries the page's code (the person gets the page as
 * their source then); a call cannot be tied to a person here, only counted.
 */
async function apiClick(req: Request, env: Env, ctx: Ctx, host: string, label: string, vhost = host): Promise<Response> {
  if (req.method !== "POST") return notFound();
  if (!sameOrigin(req.headers.get("origin"), vhost) || BOT.test(req.headers.get("user-agent") ?? "")) return new Response(null, { status: 204 });
  const k = new URL(req.url).searchParams.get("k");
  if (k !== "wa" && k !== "call") return new Response(null, { status: 204 });
  const p = await readPointer(env, label);
  if (!p || p.state !== "live") return new Response(null, { status: 204 });
  const ip = req.headers.get("cf-connecting-ip") ?? "";
  if (await readsOver(env, "click|" + (await sha256Hex(`${env.IP_SALT}|${ip}`)).slice(0, 32), 30)) return new Response(null, { status: 204 });
  try {
    const ref = new URL(req.headers.get("referer") ?? "");
    const slug = ref.hostname === vhost ? pageSlug(ref.pathname, p.langs) : null;
    if (slug !== null) count(env, ctx, host, slug, k === "wa" ? "wa_clicks" : "call_clicks");
  } catch { /* no referer */ }
  return new Response(null, { status: 204 });
}

async function apiForm(req: Request, env: Env, ctx: Ctx, host: string, label: string, vhost = host): Promise<Response> {
  if (req.method !== "POST") return notFound();
  if (!(req.headers.get("content-type") ?? "").toLowerCase().startsWith("application/json")) {
    return json(415, { ok: false, code: "invalid" });
  }
  const raw = await readLimited(req, FORM_MAX_BYTES); // 1. size, before parsing
  if (raw === null) return json(413, { ok: false, code: "too_large" });
  if (!sameOrigin(req.headers.get("origin"), vhost)) return json(403, { ok: false, code: "origin" }); // 2. origin
  const p = await readPointer(env, label);
  maybeRefresh(env, ctx, host, label, p);
  if (!p || p.state !== "live" || p.form !== "open" || overViewCap(label, p)) return json(200, { ok: false, code: "closed" });
  const minSeconds = Number(env.MIN_SECONDS ?? "3") || 3;
  const c = checkForm(raw, minSeconds); // 3. honeypot, 4. time, schema
  if (c.kind === "silent") return json(200, { ok: true });
  if (c.kind === "refuse") return json(c.status, { ok: false, code: c.code });
  const ip = req.headers.get("cf-connecting-ip") ?? "";
  if (!(await turnstileOk(env, c.token, ip, vhost))) return json(403, { ok: false, code: "invalid" }); // 5. Turnstile
  const ipHash = (await sha256Hex(`${env.IP_SALT}|${ip}`)).slice(0, 32);
  if (await ipLimited(env, ipHash)) return json(429, { ok: false, code: "limited" }); // 6. IP limit
  const { status, data } = await sitesPublic(env, {
    action: "form",
    host,
    payload: c.payload,
    ip_hash: ipHash,
    ua: (req.headers.get("user-agent") ?? "").slice(0, 200),
  });
  if (data.ok === true) return json(200, { ok: true });
  const code = typeof data.code === "string" ? data.code : "error";
  return json(code === "limited" ? 429 : status >= 500 ? 502 : 200, { ok: false, code });
}

// ------------------------------------------------------------------------------------------------ booking (US9, T060)
// Reads (options, slots) are answered from the edge cache for a few seconds: a burst of visitors costs one database
// call per minute (options) or per 15 seconds (slots) and site; site_book re-checks everything, so a stale "free"
// can only lead to a polite "just taken". The write is never cached.
const OPTIONS_TTL = 60;
const SLOTS_TTL = 15;
const NEXT_TTL = 60;
const readHits = new Map<string, number[]>();

/** Per-IP read limit: the data centre's rate limiter when bound (shared by its isolates), else this isolate's memory. */
async function readsOver(env: Env, key: string, max = 60): Promise<boolean> {
  if (env.READ_LIMIT) {
    try {
      if (!(await env.READ_LIMIT.limit({ key })).success) return true;
    } catch { /* the in-memory count below still applies */ }
  }
  const now = Date.now();
  const hits = (readHits.get(key) ?? []).filter((t) => t > now - 60_000);
  hits.push(now);
  readHits.set(key, hits);
  if (readHits.size > 10000) readHits.clear();
  return hits.length > max;
}

async function cachedRead(ctx: Ctx, cacheKey: string, ttl: number, load: () => Promise<{ status: number; data: Record<string, unknown> }>): Promise<Response> {
  const key = new Request(cacheKey);
  const hit = await caches.default.match(key);
  if (hit) return json(200, await hit.json());
  const { status, data } = await load();
  if (status !== 200) return json(502, { ok: false, code: "error" });
  // Only answers that do not depend on the moment of a refusal are kept (an "ok" or a closed site).
  if (data.ok === true || data.code === "closed") {
    ctx.waitUntil(caches.default.put(key, new Response(JSON.stringify(data), {
      headers: { "content-type": "application/json", "cache-control": `public, max-age=${ttl}` },
    })));
  }
  return json(200, data);
}

async function apiBooking(req: Request, env: Env, ctx: Ctx, host: string, label: string, path: string, vhost = host): Promise<Response> {
  if (crossSite(req.headers.get("sec-fetch-site"))) return json(403, { ok: false, code: "origin" });
  const p = await readPointer(env, label);
  maybeRefresh(env, ctx, host, label, p);
  const open = !!p && p.state === "live" && p.form === "open" && !overViewCap(label, p);
  const ip = req.headers.get("cf-connecting-ip") ?? "";
  const ipHash = (await sha256Hex(`${env.IP_SALT}|${ip}`)).slice(0, 32);

  if (path === "/_api/booking/options" || path === "/_api/booking/slots") {
    if (req.method !== "GET") return notFound();
    if (!open) return json(200, { ok: true, open: false, doctors: [] });
    if (await readsOver(env, ipHash)) return json(429, { ok: false, code: "limited" });
    if (path === "/_api/booking/options") {
      return cachedRead(ctx, `https://${host}/__booking/v${p!.v}/options`, OPTIONS_TTL, () =>
        sitesPublic(env, { action: "booking_options", host }));
    }
    const q = slotsQuery(new URL(req.url).searchParams);
    if (!q) return json(400, { ok: false, code: "invalid" });
    const k = [q.doctor_id, q.branch_id ?? "", q.item_id ?? "", q.from ?? "", q.to ?? ""].join("|");
    return cachedRead(ctx, `https://${host}/__booking/slots?k=${encodeURIComponent(k)}`, SLOTS_TTL, () =>
      sitesPublic(env, { action: "booking_slots", host, ...q }));
  }

  // Spec 026 gaps: each doctor's next free slot for the doctors cards and the hero's «أقرب ميعاد», one minute at the
  // edge per site: one options call and one slots call per doctor (at most 12, in parallel) a minute, whatever the traffic.
  if (path === "/_api/booking/next") {
    if (req.method !== "GET") return notFound();
    if (!open) return json(200, { ok: true, doctors: {}, any: null });
    if (await readsOver(env, ipHash)) return json(429, { ok: false, code: "limited" });
    return cachedRead(ctx, `https://${host}/__booking/v${p!.v}/next`, NEXT_TTL, async () => {
      const o = await sitesPublic(env, { action: "booking_options", host });
      const ds = o.status === 200 && o.data.ok === true && o.data.open === true && Array.isArray(o.data.doctors)
        ? (o.data.doctors as { id?: unknown; branches?: { id?: unknown; ahead?: unknown }[] }[]).filter((d) => typeof d.id === "string" && Array.isArray(d.branches) && d.branches.length).slice(0, 12)
        : [];
      const today = new Date();
      const day = (n: number) => new Date(today.getTime() + n * 86_400_000).toISOString().slice(0, 10);
      const per = await Promise.all(ds.map(async (d) => {
        const b = d.branches![0];
        const ahead = Math.min(Math.max(typeof b.ahead === "number" ? b.ahead : 14, 1), 30);
        const s = await sitesPublic(env, { action: "booking_slots", host, doctor_id: d.id, branch_id: b.id, from: day(0), to: day(ahead) });
        return [d.id as string, s.status === 200 ? firstFree(s.data) : null] as [string, { day: string; time?: string } | null];
      }));
      return { status: 200, data: nextAnswer(per) };
    });
  }

  if (path !== "/_api/booking/book" || req.method !== "POST") return notFound();
  if (!(req.headers.get("content-type") ?? "").toLowerCase().startsWith("application/json")) {
    return json(415, { ok: false, code: "invalid" });
  }
  const raw = await readLimited(req, BOOK_MAX_BYTES);
  if (raw === null) return json(413, { ok: false, code: "too_large" }); // 1. size, before parsing
  if (!sameOrigin(req.headers.get("origin"), vhost)) return json(403, { ok: false, code: "origin" }); // 2. origin
  if (!open) return json(200, { ok: false, code: "closed" });
  const c = checkBook(raw, Number(env.MIN_SECONDS ?? "3") || 3); // 3. honeypot, 4. time, schema
  if (c.kind === "silent") return json(200, { ok: true, kind: "requested", confirm: "reception" });
  if (c.kind === "refuse") return json(c.status, { ok: false, code: c.code });
  if (!(await turnstileOk(env, c.token, ip, vhost))) return json(403, { ok: false, code: "invalid" }); // 5. Turnstile
  if (await ipLimited(env, ipHash)) return json(429, { ok: false, code: "limited" }); // 6. IP limit (phone, site, cap: SQL)
  const { status, data } = await sitesPublic(env, {
    action: "book",
    host,
    payload: c.payload,
    ip_hash: ipHash,
    ua: (req.headers.get("user-agent") ?? "").slice(0, 200),
  });
  if (data.ok === true) {
    // T070 F1: `neutral` + `ref` = the same answer for every visitor where the outcome depends on who they are.
    const keep = ["ok", "kind", "confirm", "code_fallback", "doctor_id", "branch_id", "day", "time", "period", "number", "est", "urgent", "fee",
      "neutral", "ref"];
    return json(200, Object.fromEntries(Object.entries(data).filter(([k]) => keep.includes(k))));
  }
  const code = typeof data.code === "string" ? data.code : "error";
  return json(code === "limited" ? 429 : status >= 500 ? 502 : 200, { ok: false, code });
}


// ------------------------------------------------------------------------------------------------ WhatsApp code (US6, T043)
/**
 * `GET /_api/wa-code?page=<slug>&c=<campaign>` → `{ok, wa}`: the WhatsApp button's code of that page for the visitor's
 * campaign (the form script swaps it in), cached a day at the edge per page and campaign.
 */
async function apiWaCode(req: Request, env: Env, ctx: Ctx, host: string, label: string): Promise<Response> {
  if (req.method !== "GET") return notFound();
  if (crossSite(req.headers.get("sec-fetch-site"))) return json(403, { ok: false, code: "origin" });
  const q = new URL(req.url).searchParams;
  const page = q.get("page") ?? "", c = q.get("c") ?? "";
  if (!/^(|[a-z0-9-]{1,40})$/.test(page) || !/^[A-Za-z0-9._-]{1,60}$/.test(c)) return json(400, { ok: false, code: "invalid" });
  const p = await readPointer(env, label);
  maybeRefresh(env, ctx, host, label, p);
  if (!p || p.state !== "live" || p.v == null) return json(200, { ok: false, code: "closed" });
  const ip = req.headers.get("cf-connecting-ip") ?? "";
  if (await readsOver(env, "wa|" + (await sha256Hex(`${env.IP_SALT}|${ip}`)).slice(0, 32), 30)) return json(429, { ok: false, code: "limited" });
  return cachedRead(ctx, `https://${host}/__wa/v${p.v}?k=${encodeURIComponent(page + "|" + c)}`, 86400, () =>
    sitesPublic(env, { action: "wa_code", host, page, campaign: c }));
}

// ------------------------------------------------------------------------------------------------ admin (T017)
const ADMIN_ERRORS: Record<string, number> = {
  not_allowed: 403,
  needs_site: 404,
  not_found: 404,
  version_conflict: 409,
  invalid_value: 422,
  consent_missing: 422,
};

class AdminError extends Error {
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

async function rpc<T>(env: Env, jwt: string, fn: string, args: Record<string, unknown>): Promise<T> {
  const r = await fetch(`${env.SUPABASE_URL}/rest/v1/rpc/${fn}`, {
    method: "POST",
    headers: { apikey: env.SUPABASE_ANON_KEY, authorization: `Bearer ${jwt}`, "content-type": "application/json" },
    body: JSON.stringify(args),
  });
  const data = await r.json().catch(() => null);
  if (r.ok) return data as T;
  const msg = (data && typeof data === "object" ? (data as { message?: string }).message : "") ?? "";
  if (r.status === 401 || /jwt/i.test(msg)) throw new AdminError(401, "unauthorized");
  if (msg in ADMIN_ERRORS) throw new AdminError(ADMIN_ERRORS[msg], msg);
  throw new AdminError(502, "server_error");
}

interface Begin {
  site: Site & { root_domain?: string; state: string };
  languages: Language[];
  pages: Page[];
  data: SiteData;
  number: number;
  page_codes: Record<string, string>;
}
interface Moved {
  number: number;
  subdomain: string;
  state: Pointer["state"];
  form: Pointer["form"];
  langs: string[];
}

interface Extras {
  pixel?: string | null;
  event?: string;
  variants?: Record<string, string>;
  /** Spec 025 T303: picture sizes for srcset / image-set. */
  media?: Record<string, { w: number; h: number; v: number[] }>;
}

/** US6: the pixel in force and the variant map for the renderer (member JWT; older databases: none). */
async function extrasFor(env: Env, jwt: string, org: string): Promise<Extras> {
  try {
    const x = await rpc<Extras>(env, jwt, "site_publish_extras", { p_org: org });
    return x && typeof x === "object" ? x : {};
  } catch (e) {
    if (e instanceof AdminError && e.status !== 502) throw e;
    return {};
  }
}

interface ConsentGapRow {
  page: string;
  section: string;
  type: string;
  item: number;
  code: string;
}

/** Infra round: the site's active custom domain (member JWT; older databases or none: null). */
async function canonicalHost(env: Env, jwt: string, org: string): Promise<string | null> {
  try {
    const h = await rpc<unknown>(env, jwt, "site_canonical_host", { p_org: org });
    return typeof h === "string" && customHostOk(h) ? h : null;
  } catch (e) {
    if (e instanceof AdminError && e.status !== 502) throw e;
    return null;
  }
}

/** Refuses a publish while a testimonial or a before / after pair has no consent (SQL `site_consent_check`). */
async function consentCheck(env: Env, jwt: string, org: string): Promise<void> {
  let r: { gaps?: ConsentGapRow[] };
  try {
    r = await rpc<{ gaps?: ConsentGapRow[] }>(env, jwt, "site_consent_check", { p_org: org });
  } catch (e) {
    if (e instanceof AdminError && e.status !== 502) throw e;
    return; // older database: site_publish_commit has no gaps to check either
  }
  const gaps = Array.isArray(r?.gaps) ? r.gaps.slice(0, 50) : [];
  if (!gaps.length) return;
  const detail = gaps.slice(0, 3).map((g) => `${g.page || "home"}/${g.section} ${g.type} #${g.item} ${g.code}`).join("; ");
  throw new AdminError(422, "consent_missing", { items: gaps, detail });
}

function renderBegin(env: Env, b: Begin, preview: boolean, x: Extras = {}, codeBase?: string, origin?: string) {
  try {
    return render(b.site, b.pages, b.data, {
      codeBase,
      ...(origin ? { origin } : {}),
      pixel: typeof x.pixel === "string" ? { meta: x.pixel, event: x.event } : null,
      variants: x.variants && typeof x.variants === "object" ? x.variants : {},
      media: x.media && typeof x.media === "object" ? x.media : {},
      languages: b.languages,
      pageCodes: b.page_codes,
      rootDomain: b.site.root_domain || env.ROOT_DOMAIN,
      preview,
      minSeconds: Number(env.MIN_SECONDS ?? "3") || 3,
    });
  } catch (e) {
    if (e instanceof InvalidSiteError) {
      const detail = errorDetail(e.errors);
      console.warn(JSON.stringify({ at: "render", code: "invalid_site", site: b.site.subdomain, count: e.errors.length, detail }));
      throw new AdminError(422, "invalid_site", { errors: e.errors.slice(0, 50), detail });
    }
    throw e;
  }
}

async function putAll(env: Env, prefix: string, files: { path: string; type: string; body: string; frames?: string[] }[], meta?: Record<string, string>) {
  for (let i = 0; i < files.length; i += 10) {
    await Promise.all(files.slice(i, i + 10).map((f) => {
      const m = { ...(meta ?? {}), ...(f.frames?.length ? { frames: f.frames.join(",") } : {}) };
      return env.SITES.put(prefix + f.path, f.body, { httpMetadata: { contentType: f.type }, customMetadata: Object.keys(m).length ? m : undefined });
    }));
  }
}

const siteUrl = (env: Env, sub: string) => `https://${sub}.${env.ROOT_DOMAIN}/`;

async function admin(req: Request, env: Env, path: string): Promise<Response> {
  const origin = req.headers.get("origin");
  const allowed = (env.ADMIN_ORIGINS ?? "").split(",").map((s) => s.trim()).filter(Boolean);
  const cors: Record<string, string> = origin && allowed.includes(origin)
    ? { "access-control-allow-origin": origin, vary: "Origin" }
    : {};
  if (req.method === "OPTIONS") {
    if (!cors["access-control-allow-origin"]) return notFound();
    return new Response(null, {
      status: 204,
      headers: headers({
        ...cors,
        "access-control-allow-methods": "POST",
        "access-control-allow-headers": "authorization, content-type",
        "access-control-max-age": "600",
      }),
    });
  }
  if (req.method !== "POST" || !["/_admin/preview", "/_admin/publish", "/_admin/rollback", "/_admin/unpublish"].includes(path)) return notFound();
  // A browser page on another origin may not drive these routes (desktop app sends no Origin).
  if (origin && !cors["access-control-allow-origin"]) return json(403, { code: "origin" });
  try {
    const auth = req.headers.get("authorization") ?? "";
    const jwt = /^Bearer ([A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+)$/.exec(auth)?.[1];
    if (!jwt || jwt.length > 4096) throw new AdminError(401, "unauthorized");
    const raw = await readLimited(req, 2048);
    if (raw === null) throw new AdminError(413, "too_large");
    let body: Record<string, unknown>;
    try {
      body = JSON.parse(raw);
    } catch {
      throw new AdminError(400, "invalid_value");
    }
    if (!body || typeof body !== "object" || !isUuid(body.org_id)) throw new AdminError(400, "invalid_value");
    const org = body.org_id;

    if (path === "/_admin/preview") {
      const b = await rpc<Begin>(env, jwt, "site_publish_begin", { p_org: org, p_preview: true });
      const token = Array.from(crypto.getRandomValues(new Uint8Array(16)), (x) => x.toString(16).padStart(2, "0")).join("");
      const root = b.site.root_domain || env.ROOT_DOMAIN;
      const files = renderBegin(env, b, true, await extrasFor(env, jwt, org), `${codeOrigin(b.site.subdomain, root)}/_preview/${token}/`);
      await putAll(env, `previews/${token}/`, files, { slug: b.site.subdomain });
      return json(200, { url: `${siteUrl(env, b.site.subdomain)}_preview/${token}/`, expires_in: 3600 }, cors);
    }

    if (path === "/_admin/publish") {
      // T040: testimonials and before / after items need a consent (SEC-022); the answer names each item.
      await consentCheck(env, jwt, org);
      const b = await rpc<Begin>(env, jwt, "site_publish_begin", { p_org: org, p_preview: false });
      const root = b.site.root_domain || env.ROOT_DOMAIN;
      // Infra round: an active custom domain is the site's public origin (canonical links, sitemap, OG tags).
      const cd = await canonicalHost(env, jwt, org);
      const files = renderBegin(env, b, false, await extrasFor(env, jwt, org), `${codeOrigin(b.site.subdomain, root)}/${b.number}/`, cd ? `https://${cd}` : undefined);
      const prefix = `sites/${b.site.subdomain}/${b.number}/`;
      // Two publishes started together get the same number: the second one stops here instead of mixing files.
      const busy = await env.SITES.head(prefix + "index.html");
      if (busy && Date.now() - busy.uploaded.getTime() < 120_000) throw new AdminError(409, "version_conflict");
      await putAll(env, prefix, files);
      const enc = new TextEncoder();
      const list = files.map((f) => ({ path: f.path, bytes: enc.encode(f.body).byteLength }));
      const moved = await rpc<Moved>(env, jwt, "site_publish_commit", {
        p_org: org,
        p_number: b.number,
        p_pages: b.pages,
        p_data: b.data,
        p_files: list,
        p_bytes: list.reduce((n, f) => n + f.bytes, 0),
        p_renderer: RENDERER_VERSION,
      });
      await pointerNow(env, moved.subdomain, { v: moved.number, state: moved.state, form: moved.form, langs: moved.langs });
      lastCheck.set(moved.subdomain, Date.now());
      return json(200, { number: moved.number, url: siteUrl(env, moved.subdomain) }, cors);
    }

    if (path === "/_admin/unpublish") {
      // SQL checks sites.publish and refuses a site taken down by the platform; the pointer goes at once here and
      // within a minute in other data centres (KV read cache).
      const r = await rpc<{ subdomain: string; state: string }>(env, jwt, "site_unpublish", { p_org: org });
      await deletePointer(env, r.subdomain);
      lastCheck.set(r.subdomain, Date.now());
      return json(200, { state: "draft", url: siteUrl(env, r.subdomain) }, cors);
    }

    const n = body.number;
    if (typeof n !== "number" || !Number.isInteger(n) || n < 1) throw new AdminError(400, "invalid_value");
    const moved = await rpc<Moved>(env, jwt, "site_rollback", { p_org: org, p_number: n });
    await pointerNow(env, moved.subdomain, { v: moved.number, state: moved.state, form: moved.form, langs: moved.langs });
    lastCheck.set(moved.subdomain, Date.now());
    return json(200, { number: moved.number, url: siteUrl(env, moved.subdomain) }, cors);
  } catch (e) {
    if (e instanceof AdminError) return json(e.status, { code: e.code, ...e.extra }, cors);
    console.error(JSON.stringify({ at: "admin", path, error: String((e as Error)?.message ?? e).slice(0, 300) }));
    return json(500, { code: "server_error" }, cors);
  }
}

// ------------------------------------------------------------------------------------------------ code origin (spec 025)
/**
 * `https://<label>--code.<root>/<version>/<file>` (live version only) and `/_preview/<token>/<file>`: the custom code
 * documents of a site, on an origin that is not the site's (no cookies, no access to the site's pages: the page frames
 * them with a sandbox without allow-same-origin). Same rules as pages: nothing for a site that is taken down or not
 * live, only the live version, previews for an hour. Headers: code.ts `codeHeaders` (own CSP with sandbox, framed only
 * by the clinic's site, noindex, no referrer).
 */
async function serveCode(req: Request, env: Env, ctx: Ctx, label: string, path: string): Promise<Response> {
  if (req.method !== "GET" && req.method !== "HEAD") return notFound();
  const cp = codePath(path);
  if (!cp) return notFound();
  const p = await readPointer(env, label);
  if (!p || p.state === "taken_down") return notFound();
  const site = `https://${label}.${env.ROOT_DOMAIN}` + (p.cd && customHostOk(p.cd) ? ` https://${p.cd}` : "");
  const h = (cache: string) => {
    const x = new Headers(codeHeaders(site));
    x.set("Strict-Transport-Security", "max-age=31536000");
    x.set("cache-control", cache);
    return x;
  };
  if ("version" in cp) {
    if (p.state !== "live" || p.v !== cp.version) return notFound();
    const out = await fromStore(env, ctx, `https://${label}--code.${env.ROOT_DOMAIN}/__v${cp.version}/${cp.file}`,
      `sites/${label}/${cp.version}/_code/${cp.file}`, 200);
    if (!out) return notFound();
    return new Response(req.method === "HEAD" ? null : out.body, { headers: h("public, max-age=60, s-maxage=86400, no-transform") });
  }
  const obj = await env.SITES.get(`previews/${cp.token}/_code/${cp.file}`);
  if (!obj || obj.customMetadata?.slug !== label || Date.now() - obj.uploaded.getTime() > PREVIEW_TTL_MS) return notFound();
  return new Response(req.method === "HEAD" ? null : obj.body, { headers: h("no-store, no-transform") });
}

/** `/_fonts/<file>`: the self-hosted fonts of the catalogue (R2 `fonts/<file>`), immutable, same origin. */
async function serveFont(req: Request, env: Env, ctx: Ctx, host: string, path: string): Promise<Response> {
  const m = FONT_FILE.exec(path);
  if (!m || (req.method !== "GET" && req.method !== "HEAD")) return notFound();
  const out = await fromStore(env, ctx, `https://${host}/__fonts/${m[1]}`, `fonts/${m[1]}`, 200);
  if (!out) return notFound();
  return new Response(req.method === "HEAD" ? null : out.body, {
    headers: headers({ "content-type": "font/woff2", "cache-control": "public, max-age=31536000, immutable", "Cross-Origin-Resource-Policy": "same-origin" }),
  });
}

/**
 * `https://static.<root>/_edge/site_{ai,schema}.<hash>.js`: the sites-ai / platform-admin bundle (R2 `platform/edge/<file>`), fetched by the Edge
 * Function on a cold start and used only when its SHA-256 is the one deployed with it. Content-hashed: immutable. Served
 * as text (never run by a browser), on the static host only.
 */
async function serveEdge(req: Request, env: Env, ctx: Ctx, host: string, path: string): Promise<Response> {
  const m = EDGE_FILE.exec(path);
  if (!m || !isStaticHost(host, env.ROOT_DOMAIN) || (req.method !== "GET" && req.method !== "HEAD")) return notFound();
  const out = await fromStore(env, ctx, `https://${host}/__edge/${m[1]}`, `platform/edge/${m[1]}`, 200);
  if (!out) return notFound();
  return new Response(req.method === "HEAD" ? null : out.body, {
    headers: headers({ "content-type": "text/plain; charset=utf-8", "cache-control": "public, max-age=31536000, immutable", "Cross-Origin-Resource-Policy": "same-origin" }),
  });
}

/**
 * `/_lib/<key>.webp`: a thumbnail of the platform's section library (spec 025 T203), R2 `platform/library/<key>.webp`.
 * Platform files (not in any clinic's quota), the same on every site host; refreshed when the library is re-rendered.
 */
const LIB_THUMB = /^\/_lib\/([a-z0-9_]{2,40})\.webp$/;
/** `/_lib/samples/<name>.webp`: a platform sample picture (src/samples.ts), R2 `platform/samples/<name>.webp`. */
const LIB_SAMPLE = /^\/_lib\/samples\/([a-z0-9_]{2,40})\.webp$/;
async function serveLibThumb(req: Request, env: Env, ctx: Ctx, host: string, path: string): Promise<Response> {
  const sm = LIB_SAMPLE.exec(path);
  const m = sm ? null : LIB_THUMB.exec(path);
  if ((!m && !sm) || (req.method !== "GET" && req.method !== "HEAD")) return notFound();
  const out = sm
    ? await fromStore(env, ctx, `https://${host}/__lib2/samples/${sm[1]}`, `platform/samples/${sm[1]}.webp`, 200)
    : await fromStore(env, ctx, `https://${host}/__lib2/${m![1]}`, `platform/library/${m![1]}.webp`, 200);
  if (!out) return notFound();
  return new Response(req.method === "HEAD" ? null : out.body, {
    headers: headers({ "content-type": "image/webp", "cache-control": "public, max-age=86400", "Cross-Origin-Resource-Policy": "same-origin" }),
  });
}

// ------------------------------------------------------------------------------------------------ admin console
/**
 * The platform-admin console at `https://<root>/admincontrol/` (apex only; admin/README.md). Static files from R2
 * `platform/admincontrol/<file>`, uploaded by tool/publish_admin.sh from tool/build_admin_site.py. The page holds only
 * public values (project URL, publishable key); every action is checked by the `platform-admin` Edge Function.
 * Read from R2 on every request (no edge copy): a republish is live at once, and the page is used by a few people.
 */
function consoleHeaders(env: Env, extra: Record<string, string>, hashes: string[] = []): Headers {
  const h = new Headers({
    "Content-Security-Policy": consoleCsp(env.SUPABASE_URL, hashes),
    "X-Frame-Options": "DENY",
    "Referrer-Policy": "no-referrer",
    "X-Robots-Tag": "noindex, nofollow",
    "X-Content-Type-Options": "nosniff",
    "Strict-Transport-Security": "max-age=31536000",
    "Permissions-Policy": "camera=(), microphone=(), geolocation=(), payment=(), usb=()",
    "Cross-Origin-Opener-Policy": "same-origin",
    "Cross-Origin-Resource-Policy": "same-origin",
  });
  for (const [k, v] of Object.entries(extra)) h.set(k, v);
  return h;
}

const consoleNotFound = (env: Env) =>
  new Response("Not found\n", { status: 404, headers: consoleHeaders(env, { "content-type": CONTENT_TYPES.txt, "cache-control": "no-store" }) });

async function serveConsole(req: Request, env: Env, url: URL): Promise<Response> {
  const c = consoleFile(url.pathname);
  if (!c || (req.method !== "GET" && req.method !== "HEAD")) return consoleNotFound(env);
  if ("redirect" in c) {
    return new Response(null, { status: 301, headers: consoleHeaders(env, { location: c.redirect + url.search, "cache-control": "no-store" }) });
  }
  const obj = await env.SITES.get(CONSOLE_PREFIX + c.file);
  if (!obj) return consoleNotFound(env);
  // Nothing here is content-hashed: the page and its config are never stored, the rest only briefly. `no-transform`
  // keeps the edge from injecting anything into the page (e.g. the zone's Web Analytics beacon, which the CSP refuses).
  const cache = c.file === "index.html" || c.file === "config.js" ? "no-store, no-transform" : "public, max-age=300, no-transform";
  if (c.type.startsWith("text/html")) {
    const html = await new Response(obj.body).text();
    const hashes = await inlineScriptHashes(html);
    return new Response(req.method === "HEAD" ? null : html, { headers: consoleHeaders(env, { "content-type": c.type, "cache-control": cache }, hashes) });
  }
  return new Response(req.method === "HEAD" ? null : obj.body, { headers: consoleHeaders(env, { "content-type": c.type, "cache-control": cache }) });
}

// ------------------------------------------------------------------------------------------------ web test build
/** The quick web build of the app on `app.<root>`: R2 `platform/webapp/`, SPA fallback to index.html. */
async function serveWebapp(req: Request, env: Env, url: URL): Promise<Response> {
  if (req.method !== "GET" && req.method !== "HEAD") return new Response("Method not allowed\n", { status: 405 });
  const f = webappFile(url.pathname);
  let obj = f ? await env.SITES.get(WEBAPP_PREFIX + f.file) : null;
  let type = f?.type ?? "";
  let file = f?.file ?? "";
  if (!obj) {
    // Not a stored file: a Flutter route → the app's index.html. Missing assets (a path with an extension) stay 404.
    if (f && /\.[a-z0-9]{1,5}$/i.test(f.file) && f.file !== "index.html") return new Response("Not found\n", { status: 404 });
    obj = await env.SITES.get(WEBAPP_PREFIX + "index.html");
    if (!obj) return new Response("Not found\n", { status: 404 });
    type = "text/html; charset=utf-8";
    file = "index.html";
  }
  const noStore = ["index.html", "flutter_bootstrap.js", "flutter.js", "flutter_service_worker.js", "version.json", "manifest.json"];
  const h = new Headers({
    "content-type": type,
    // Assets may be compressed by Cloudflare (brotli/gzip): main.dart.js is ~12 MB raw and ~3 MB compressed, so
    // `no-transform` (which blocks compression) stays only on the small no-store files. The raw size goes in
    // `x-bx-size` so the loading screen can show real progress even when the compressed response has no length.
    "cache-control": noStore.includes(file) ? "no-store, no-transform" : "public, max-age=3600",
    "x-bx-size": String(obj.size),
    "X-Robots-Tag": "noindex, nofollow",
    "X-Content-Type-Options": "nosniff",
    "Referrer-Policy": "no-referrer",
    "Strict-Transport-Security": "max-age=31536000",
  });
  return new Response(req.method === "HEAD" ? null : obj.body, { headers: h });
}

// ------------------------------------------------------------------------------------------------ entry
/** The public routes of a site, on its subdomain (`vhost` = `host`) or on its custom domain (`vhost` = that domain). */
async function siteRoutes(req: Request, env: Env, ctx: Ctx, url: URL, host: string, label: string, vhost: string): Promise<Response> {
  const path = url.pathname;
  if (path.startsWith("/media/")) {
    const p = await readPointer(env, label);
    // Over the monthly view cap, images are not served to obvious bots (people still see the whole page).
    if (overViewCap(label, p) && BOT.test(req.headers.get("user-agent") ?? "")) return notFound();
    return (await serveMedia(req, env, label, path, p?.state ?? null, (x) => ctx.waitUntil(x.catch(() => {})))) ?? notFound();
  }
  if (path === "/_api/state") return await apiState(req, env, ctx, host, label, vhost);
  if (path === "/_api/form") return await apiForm(req, env, ctx, host, label, vhost);
  if (path === "/_api/click") return await apiClick(req, env, ctx, host, label, vhost);
  if (path.startsWith("/_api/booking/")) return await apiBooking(req, env, ctx, host, label, path, vhost);
  if (path === "/_api/wa-code") return await apiWaCode(req, env, ctx, host, label);
  // Previews belong to the editor: the subdomain only.
  if (path.startsWith("/_preview/")) return req.method === "GET" && vhost === host ? await servePreview(env, label, path) : notFound();
  if (path.startsWith("/q/")) {
    const q = qrRoute(path);
    return q ? await serveQr(req, env, ctx, vhost, label, q, host) : notFound();
  }
  if (path.startsWith("/_fonts/")) return await serveFont(req, env, ctx, host, path);
  if (path.startsWith("/_lib/")) return await serveLibThumb(req, env, ctx, host, path);
  if (path.startsWith("/_")) return notFound(); // `/_code/…` included: custom code is served by the code origin only
  if (req.method !== "GET" && req.method !== "HEAD") return notFound();
  return await serveSite(req, env, ctx, host, label, path, url.search, vhost);
}

export default {
  async fetch(req: Request, env: Env, ctx: Ctx): Promise<Response> {
    const url = new URL(req.url);
    const host = url.hostname.toLowerCase();
    const code = codeLabel(host, env.ROOT_DOMAIN);
    if (code) return await serveCode(req, env, ctx, code, url.pathname).catch(() => notFound());
    if (url.pathname.startsWith("/_edge/")) return await serveEdge(req, env, ctx, host, url.pathname).catch(() => notFound());
    // Infra round: platform-admin's purge and orphan check (static host only, PURGE_SECRET).
    if (url.pathname.startsWith("/_internal/") && isStaticHost(host, env.ROOT_DOMAIN)) {
      if (url.pathname.startsWith("/_internal/kb/")) {
        return await kbRoute(req, env as never, (b) => sitesPublic(env, b), url).catch(() => json(500, { code: "server_error" }));
      }
      return await internalRoute(req, env as never, (b) => sitesPublic(env, b), url.pathname).catch(() => json(500, { code: "server_error" }));
    }
    // The admin console lives on the apex only; a site host never reaches it (and `admincontrol` is a reserved label).
    if (isApexHost(host, env.ROOT_DOMAIN) && (url.pathname === ADMIN_CONSOLE || url.pathname.startsWith(ADMIN_CONSOLE + "/"))) {
      return await serveConsole(req, env, url).catch(() => notFound());
    }
    // The apex route is the prefix `bondxtech.com/admincontrol*`: a neighbour such as `/admincontrol-x` is not ours and
    // goes on to the apex's own origin (the Pages project) exactly as before.
    if (isApexHost(host, env.ROOT_DOMAIN) && url.pathname.startsWith(ADMIN_CONSOLE)) return await fetch(req);
    if (isWebappHost(host, env.ROOT_DOMAIN)) {
      // Clinic files on R2 (bill photos, patient files, logo): the app's own host, member JWT checked by SQL.
      if (url.pathname.startsWith(FILES_PREFIX)) return await filesRoute(req, env as never, url).catch(() => json(500, { code: "server_error" }));
      return await serveWebapp(req, env, url).catch(() => notFound());
    }
    const root = env.ROOT_DOMAIN.toLowerCase();
    if (host !== root && !host.endsWith("." + root)) {
      // Infra round: a clinic's own domain (Cloudflare for SaaS). Served only while the database marks it active.
      try {
        const m = await resolveCustom(env, ctx, (b) => sitesPublic(env, b), host);
        if (!m) return notFound();
        if (m.to) return redirectResponse(`https://${m.to}${url.pathname}${url.search}`, 301);
        return await siteRoutes(req, env, ctx, url, `${m.label}.${env.ROOT_DOMAIN}`, m.label, host);
      } catch {
        return json(500, { code: "server_error" });
      }
    }
    const label = siteLabel(host, env.ROOT_DOMAIN);
    if (!label) return notFound(); // apex, www, reserved and malformed names: no KV, no R2
    const path = url.pathname;
    try {
      if (DOMAIN_ROUTES.includes(path)) return await domainRoute(req, env, host, path);
      if (path.startsWith("/_editor") || path.startsWith("/_admin/")) {
        const r = await editorRoutes(req, env, host, label, path);
        if (r) return r;
      }
      if (path.startsWith("/_admin/")) return await admin(req, env, path);
      return await siteRoutes(req, env, ctx, url, host, label, host);
    } catch {
      return json(500, { code: "server_error" });
    }
  },

  /** Infra round, hourly: what deleted clinics left in R2 / KV, and the custom domains still waiting for DNS. */
  async scheduled(_ev: unknown, env: Env, ctx: Ctx): Promise<void> {
    ctx.waitUntil(purgePending(env as never, (b) => sitesPublic(env, b)).catch(() => 0));
    ctx.waitUntil(fetch(`${env.SUPABASE_URL}/functions/v1/site-domain`, {
      method: "POST",
      headers: { "content-type": "application/json", "x-sites-secret": env.SITES_SECRET },
      body: JSON.stringify({ action: "recheck_all" }),
    }).catch(() => null));
  },
};
