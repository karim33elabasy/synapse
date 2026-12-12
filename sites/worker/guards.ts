// Pure helpers of the Worker (spec 024, contracts/worker-http.md): host names, paths, the public form guards.
// No bindings, no I/O: tested by `guards.test.ts` with `node --test`.

/** Names that never serve a site (SEC-026; the SQL list `site_reserved_names` is the authority for new names). */
export const RESERVED = new Set([
  "www", "app", "api", "admin", "mail", "editor", "cdn", "login", "status", "sites", "sites-api", "synapse", "bondx",
  "bondxtech", "support", "help", "billing", "pay", "secure", "account", "docs", "blog", "dev", "test", "staging",
  "smtp", "imap", "pop", "ftp", "ns1", "ns2", "mx", "webmail", "auth", "oauth", "sso", "signin", "signup",
  "register", "dashboard", "console", "static", "assets", "media", "files", "img", "images", "preview", "beta",
  "demo", "root", "system", "official", "payments", "wallet", "bank", "verify", "security", "team", "company",
  "admincontrol",
]);

const LABEL = /^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$/;

/** `<label>.<root>` → label; the apex, deeper names, malformed and reserved labels → null. */
export function siteLabel(host: string, root: string): string | null {
  const h = host.toLowerCase().replace(/:\d{1,5}$/, "").replace(/\.$/, "");
  const suffix = "." + root.toLowerCase();
  if (!h.endsWith(suffix)) return null;
  const label = h.slice(0, -suffix.length);
  if (!LABEL.test(label) || label.includes("--") || RESERVED.has(label)) return null;
  return label;
}

/**
 * `<label>--code.<root>` → the site label whose custom code this host serves (spec 025), else null. A clinic's own
 * label can never end in `--code` (no `--` in subdomains), so the code origin never collides with a site.
 */
export function codeLabel(host: string, root: string): string | null {
  const h = host.toLowerCase().replace(/:\d{1,5}$/, "").replace(/\.$/, "");
  const suffix = "--code." + root.toLowerCase();
  if (!h.endsWith(suffix)) return null;
  const label = h.slice(0, -suffix.length);
  if (!LABEL.test(label) || label.includes("--") || RESERVED.has(label)) return null;
  return label;
}

/** A code origin path: `/<version>/<file>` or `/_preview/<token>/<file>` (file = `<page>-<node>.html`). */
export function codePath(path: string): { version: number; file: string } | { token: string; file: string } | null {
  const v = /^\/([1-9][0-9]{0,6})\/((?:index|[a-z0-9-]{1,40})-[a-z0-9]{1,12}\.html)$/.exec(path);
  if (v) return { version: Number(v[1]), file: v[2] };
  const p = /^\/_preview\/([0-9a-f]{32})\/((?:index|[a-z0-9-]{1,40}|p)-[a-z0-9]{1,12}\.html)$/.exec(path);
  return p ? { token: p[1], file: p[2] } : null;
}

/** A self-hosted font file: the spec 025 catalogue (`/_fonts/<name>-<subset>-<weight>-normal.woff2`) or a design-language
 * theme file of spec 026 (`/_fonts/<family>-<ar|la>[-<weight>][-italic].woff2`, src/themes/fonts.ts). */
export const FONT_FILE = /^\/_fonts\/([a-z0-9-]{3,40}-(?:arabic|latin)-[47]00-normal\.woff2|[a-z]{3,12}-(?:ar|la)(?:-[1-9]00)?(?:-italic)?\.woff2)$/;

/**
 * A platform file for the Edge Functions on the platform's static host (`static.<root>`, a reserved name that never
 * serves a site): `/_edge/site_ai.<sha256 first 16 hex>.js` (sites-ai) or `/_edge/site_schema.<...>.js` (platform-admin), built by sites/build_schema.mjs.
 */
export const EDGE_FILE = /^\/_edge\/(site_(?:ai|schema)\.[0-9a-f]{16}\.js)$/;
/** `static.<root>` (any case, optional port or trailing dot) → true. */
export function isStaticHost(host: string, root: string): boolean {
  return host.toLowerCase().replace(/:\d{1,5}$/, "").replace(/\.$/, "") === "static." + root.toLowerCase();
}

/**
 * The platform-admin console on the apex (`https://<root>/admincontrol/`, admin/README.md): its files sit in R2 under
 * `platform/admincontrol/` (tool/publish_admin.sh). Only the apex host (any case, optional port or trailing dot).
 */
export const ADMIN_CONSOLE = "/admincontrol";
export function isApexHost(host: string, root: string): boolean {
  return host.toLowerCase().replace(/:\d{1,5}$/, "").replace(/\.$/, "") === root.toLowerCase();
}
/** Content types of the console's files, by extension ("" = a file without one, e.g. a LICENSE). */
export const CONSOLE_TYPES: Record<string, string> = {
  html: "text/html; charset=utf-8", js: "text/javascript; charset=utf-8", css: "text/css; charset=utf-8",
  ttf: "font/ttf", woff2: "font/woff2", png: "image/png", svg: "image/svg+xml", ico: "image/x-icon",
  txt: "text/plain; charset=utf-8", "": "text/plain; charset=utf-8",
};
/**
 * A path under the console → `{file}` (relative to the prefix; `/admincontrol/` → index.html), `{redirect}` for the bare
 * `/admincontrol`, or null (not the console, or a name it never serves: traversal, dot files, odd characters, unknown
 * types, more than three levels).
 */
export function consoleFile(path: string): { file: string; type: string } | { redirect: string } | null {
  if (path === ADMIN_CONSOLE) return { redirect: ADMIN_CONSOLE + "/" };
  if (!path.startsWith(ADMIN_CONSOLE + "/")) return null;
  const rest = path.slice(ADMIN_CONSOLE.length + 1);
  const file = rest === "" ? "index.html" : rest;
  if (!/^(?:[a-z0-9][a-z0-9_-]{0,39}\/){0,2}[A-Za-z0-9][A-Za-z0-9_-]{0,63}(?:\.[a-z0-9]{1,5})?$/.test(file)) return null;
  const dot = file.lastIndexOf(".");
  const ext = dot > file.lastIndexOf("/") ? file.slice(dot + 1) : "";
  const type = CONSOLE_TYPES[ext];
  return type ? { file, type } : null;
}

export const CONSOLE_PREFIX = "platform/admincontrol/";
/** The pinned supabase-js the console loads (same URL and SRI as tool/build_admin_site.py; a test keeps them equal). */
export const CONSOLE_SUPABASE_JS = "https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/dist/umd/supabase.min.js";

/** SHA-256 sources of the page's inline `<script>` blocks, computed like tool/build_admin_site.py does for its meta CSP. */
export async function inlineScriptHashes(html: string): Promise<string[]> {
  const out: string[] = [];
  for (const m of html.matchAll(/<script>([\s\S]*?)<\/script>/g)) {
    const d = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(m[1])));
    let bin = "";
    for (const b of d) bin += String.fromCharCode(b);
    out.push(`'sha256-${btoa(bin)}'`);
  }
  return out;
}

/** Self, the pinned supabase-js and the page's own inline scripts; data only to this Supabase project (https + wss). */
export function consoleCsp(supabaseUrl: string, hashes: string[] = []): string {
  const sb = /^https:\/\/[a-z0-9-]+\.supabase\.co$/.test(supabaseUrl) ? supabaseUrl : "";
  const connect = sb ? `${sb} wss://${sb.slice(8)}` : "'none'";
  return [
    "default-src 'none'",
    `script-src 'self' ${CONSOLE_SUPABASE_JS}${hashes.length ? " " + hashes.join(" ") : ""}`,
    "style-src 'self' 'unsafe-inline'",
    `connect-src ${connect}`,
    "img-src 'self' data:",
    "font-src 'self'",
    "base-uri 'none'",
    "form-action 'none'",
    "object-src 'none'",
    "frame-ancestors 'none'",
  ].join("; ");
}

/** A path inside a site: only safe characters, no `..`, no double slashes. */
const SAFE_PATH = /^\/(?:[a-z0-9._-]+\/)*[a-z0-9._-]*$/;

/**
 * URL path → file of a version (`/` → `index.html`, `/en/` → `en/index.html`, `/assets/site.css` →
 * `assets/site.css`). Null when the path cannot be a file. `redirect` is set for `/page` → `/page/`.
 */
export function fileFor(path: string): { file: string; redirect?: string } | null {
  if (path.length > 200 || !SAFE_PATH.test(path) || path.includes("..") || path.includes("/.")) return null;
  if (path.endsWith("/")) return { file: path.slice(1) + "index.html" };
  const last = path.slice(path.lastIndexOf("/") + 1);
  if (last.includes(".")) return { file: path.slice(1) };
  return { file: path.slice(1) + "/index.html", redirect: path + "/" };
}

/** Language of a path (`/en/…` → `en` when the site shows it), else the default language. */
export function langOf(path: string, langs: string[]): string {
  const first = path.split("/")[1] ?? "";
  return langs.slice(1).includes(first) ? first : langs[0] ?? "ar";
}

/** Page slug of an HTML path for the visit counts: `/` → `''`, `/en/privacy/` → `privacy`. */
export function pageSlug(path: string, langs: string[]): string | null {
  const parts = path.split("/").filter(Boolean);
  if (parts.length && langs.slice(1).includes(parts[0])) parts.shift();
  if (parts.length > 1) return null;
  const slug = parts[0] ?? "";
  return /^(|[a-z0-9-]{1,40})$/.test(slug) ? slug : null;
}

export const FORM_MAX_BYTES = 4 * 1024;

/** Keys of contracts/sql-functions.md that go on to `sites-public`; everything else is dropped (SEC-007). */
export const FORM_KEYS = [
  "page", "name", "phone", "doctor_id", "item_id", "day", "note", "consent",
  "utm_source", "utm_medium", "utm_campaign", "utm_content", "fbclid", "gclid", "ad_id", "ref_host",
  // US6: a UUID the pixel's generic event shares with the server event (SQL keeps a UUID only).
  "event_id",
  // Spec 030: the visit is for someone else on this phone (SQL keeps "1", a known relation and a clean name).
  "for_other", "relation", "booker",
] as const;

const LIMITS: Record<string, number> = {
  page: 40, name: 80, phone: 30, doctor_id: 36, item_id: 36, day: 10, note: 500, consent: 40,
  utm_source: 100, utm_medium: 100, utm_campaign: 100, utm_content: 100, fbclid: 300, gclid: 300, ad_id: 30,
  ref_host: 100, event_id: 36, for_other: 1, relation: 10, booker: 80,
};

export type FormCheck =
  | { kind: "send"; payload: Record<string, string>; token: string }
  /** Looks like a bot: answer `{ok:true}` and store nothing (SEC-009). */
  | { kind: "silent" }
  | { kind: "refuse"; status: number; code: string };

/**
 * The checks of `POST /_api/form` after size and origin: a JSON object, honeypot empty, time since page load at least
 * `minSeconds`, a Turnstile token present, every kept field a string within its limit.
 */
export function checkForm(raw: string, minSeconds: number): FormCheck {
  let body: unknown;
  try {
    body = JSON.parse(raw);
  } catch {
    return { kind: "refuse", status: 400, code: "invalid" };
  }
  if (!body || typeof body !== "object" || Array.isArray(body)) return { kind: "refuse", status: 400, code: "invalid" };
  const b = body as Record<string, unknown>;
  if (b.website !== undefined && b.website !== "") return { kind: "silent" };
  const elapsed = typeof b.elapsed_ms === "number" ? b.elapsed_ms : Number.NaN;
  if (!Number.isFinite(elapsed) || elapsed < minSeconds * 1000) return { kind: "silent" };
  const token = typeof b.turnstile === "string" ? b.turnstile : "";
  if (token.length < 10 || token.length > 2048) return { kind: "refuse", status: 403, code: "invalid" };
  const payload: Record<string, string> = {};
  for (const k of FORM_KEYS) {
    const v = b[k];
    if (v === undefined || v === null || v === "") continue;
    if (typeof v !== "string" || v.length > LIMITS[k]) return { kind: "refuse", status: 400, code: "invalid" };
    payload[k] = v;
  }
  if (b.page === "") payload.page = ""; // the home page
  if (!payload.name || !payload.phone || payload.page === undefined) {
    return { kind: "refuse", status: 400, code: "invalid" };
  }
  return { kind: "send", payload, token };
}

/** `Origin` must be the site itself (same-origin form). */
export function sameOrigin(origin: string | null, host: string): boolean {
  return origin === `https://${host.toLowerCase()}`;
}

/** Reads at most `max` bytes of a body; null when it is larger (checked before parsing, SEC-007). */
export async function readLimited(req: Request, max: number): Promise<string | null> {
  const declared = Number(req.headers.get("content-length") ?? "0");
  if (declared > max) return null;
  if (!req.body) return "";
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
  return new TextDecoder().decode(all);
}

export async function sha256Hex(text: string): Promise<string> {
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return Array.from(new Uint8Array(buf), (x) => x.toString(16).padStart(2, "0")).join("");
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export const isUuid = (v: unknown): v is string => typeof v === "string" && UUID.test(v);

/** Crawlers and link previews are not visits (research R7). */
export const BOT = /bot|crawl|spider|slurp|preview|facebookexternalhit|whatsapp|telegram|headless|lighthouse/i;

// ------------------------------------------------------------------------------------------------ online booking (US9)
export const BOOK_MAX_BYTES = 4 * 1024;

/** Keys of `POST /_api/booking/book` that go on to `sites-public` (site_book), with their limits. */
export const BOOK_LIMITS: Record<string, number> = {
  page: 40, idem: 64, name: 80, phone: 30, consent: 40, note: 300, doctor_id: 36, branch_id: 36, item_id: 36,
  period_id: 36, day: 10, time: 5, utm_source: 100, utm_medium: 100, utm_campaign: 100, utm_content: 100,
  fbclid: 300, gclid: 300, ad_id: 30, ref_host: 100,
  // Spec 030: "for someone else" (SQL keeps "1" and a known relation only).
  for_other: 1, relation: 10, booker: 80,
  // US10: "1" asks for the urgent visit today (SQL decides whether it is offered and books it).
  urgent: 1,
};
const IDEM = /^[A-Za-z0-9_-]{16,64}$/;
const DAY = /^\d{4}-\d{2}-\d{2}$/;
const HHMM = /^([01]\d|2[0-3]):[0-5][05]$/;

/**
 * The checks of `POST /_api/booking/book` after size and origin, as for the form: honeypot empty and time since page
 * load at least `minSeconds` (else a silent "ok"), a Turnstile token, every kept field a string within its limit, the
 * ids and the day well formed, an idempotency key. Unknown keys (an org_id, a site_id …) are dropped.
 */
export function checkBook(raw: string, minSeconds: number): FormCheck {
  let body: unknown;
  try {
    body = JSON.parse(raw);
  } catch {
    return { kind: "refuse", status: 400, code: "invalid" };
  }
  if (!body || typeof body !== "object" || Array.isArray(body)) return { kind: "refuse", status: 400, code: "invalid" };
  const b = body as Record<string, unknown>;
  if (b.website !== undefined && b.website !== "") return { kind: "silent" };
  const elapsed = typeof b.elapsed_ms === "number" ? b.elapsed_ms : Number.NaN;
  if (!Number.isFinite(elapsed) || elapsed < minSeconds * 1000) return { kind: "silent" };
  const token = typeof b.turnstile === "string" ? b.turnstile : "";
  if (token.length < 10 || token.length > 2048) return { kind: "refuse", status: 403, code: "invalid" };
  const payload: Record<string, string> = {};
  for (const [k, max] of Object.entries(BOOK_LIMITS)) {
    const v = b[k];
    if (v === undefined || v === null || (v === "" && k !== "page")) continue;
    if (typeof v !== "string" || v.length > max) return { kind: "refuse", status: 400, code: "invalid" };
    payload[k] = v;
  }
  const bad = !payload.name || !payload.phone || payload.page === undefined || !IDEM.test(payload.idem ?? "") ||
    !isUuid(payload.doctor_id) || !DAY.test(payload.day ?? "") ||
    (payload.branch_id !== undefined && !isUuid(payload.branch_id)) ||
    (payload.item_id !== undefined && !isUuid(payload.item_id)) ||
    (payload.period_id !== undefined && !isUuid(payload.period_id)) ||
    (payload.time !== undefined && !HHMM.test(payload.time)) ||
    (payload.urgent !== undefined && payload.urgent !== "1");
  if (bad) return { kind: "refuse", status: 400, code: "invalid" };
  return { kind: "send", payload, token };
}

/**
 * `GET /_api/booking/slots` query → the canonical parameters (or null when malformed). `from` / `to` must lie within
 * yesterday … 120 days ahead (UTC; SQL clamps again to the clinic's own window), so random dates cannot multiply the
 * edge-cache keys into database calls.
 */
export function slotsQuery(q: URLSearchParams, now = Date.now()): { doctor_id: string; branch_id?: string; item_id?: string; from?: string; to?: string } | null {
  const doctor = q.get("doctor") ?? "";
  if (!isUuid(doctor)) return null;
  const out: { doctor_id: string; branch_id?: string; item_id?: string; from?: string; to?: string } = { doctor_id: doctor.toLowerCase() };
  for (const [k, key] of [["branch", "branch_id"], ["service", "item_id"]] as const) {
    const v = q.get(k);
    if (v) {
      if (!isUuid(v)) return null;
      out[key] = v.toLowerCase();
    }
  }
  for (const k of ["from", "to"] as const) {
    const v = q.get(k);
    if (v) {
      if (!DAY.test(v)) return null;
      const t = Date.parse(v + "T00:00:00Z");
      if (!Number.isFinite(t) || t < now - 2 * 86_400_000 || t > now + 120 * 86_400_000) return null;
      out[k] = v;
    }
  }
  return out;
}

/** A cross-site page may not read the booking API (browsers send `Sec-Fetch-Site`; tools send nothing). */
export function crossSite(secFetchSite: string | null): boolean {
  return secFetchSite !== null && secFetchSite !== "same-origin" && secFetchSite !== "none";
}

// ------------------------------------------------------------------------------------------------ US6: QR and A / B
const QR = /^\/q\/([a-z0-9]{6})(\.svg)?$/;

/** An editor page slug carried by the one-time link (`?page=`): a non-home page's slug (home is the default). */
export const EDITOR_PAGE = /^[a-z0-9-]{1,40}$/;

/** `/q/<code>` (redirect) or `/q/<code>.svg` (the QR image); anything else under `/q/` is not one. */
export function qrRoute(path: string): { code: string; svg: boolean } | null {
  const m = QR.exec(path);
  return m ? { code: m[1], svg: !!m[2] } : null;
}

/** Where a scan goes: the page with the campaign attached (neutral code only; nothing about the clinic's services). */
export function qrTarget(path: string, campaign: string | null): string {
  const safe = /^\/(?:[a-z0-9-]{1,40}\/)?$/.test(path) ? path : "/";
  return campaign && /^[a-z0-9]{6}$/.test(campaign)
    ? `${safe}?utm_source=qr&utm_medium=print&utm_campaign=${campaign}`
    : safe;
}

/** The A / B cookie's lifetime (30 days); first-party, no personal data: only `a` or `b`. */
export const VARIANT_MAX_AGE = 30 * 24 * 3600;
export const variantCookieName = (slug: string) => `sv_${slug || "home"}`;

/** A cookie's value from a `Cookie` header. */
export function cookieValue(header: string | null, name: string): string | null {
  for (const part of (header ?? "").split(";")) {
    const i = part.indexOf("=");
    if (i > 0 && part.slice(0, i).trim() === name) return part.slice(i + 1).trim();
  }
  return null;
}

/**
 * The A / B split of a page request (US6). `ab` maps page A's slug to variant B's (the live version's pairs). A visitor
 * keeps the variant of their cookie; a new one gets 50/50 by `rand` (0 ≤ rand < 1) and a cookie. Variant B is served
 * from B's file at A's address. Null when the path is not an HTML page of a page under test.
 */
export function splitPage(path: string, langs: string[], ab: Record<string, string> | undefined, cookie: string | null,
  rand: number): { path: string; variant: "a" | "b"; setCookie: string | null } | null {
  if (!ab || !path.endsWith("/")) return null;
  const slug = pageSlug(path, langs);
  if (slug === null || !(slug in ab)) return null;
  const b = ab[slug];
  if (typeof b !== "string" || !/^[a-z0-9-]{1,40}$/.test(b)) return null;
  const name = variantCookieName(slug);
  const had = cookieValue(cookie, name);
  const variant: "a" | "b" = had === "a" || had === "b" ? had : rand < 0.5 ? "a" : "b";
  const setCookie = had === variant
    ? null
    : `${name}=${variant}; Path=/; Max-Age=${VARIANT_MAX_AGE}; Secure; HttpOnly; SameSite=Lax`;
  if (variant === "a") return { path, variant, setCookie };
  const lang = langOf(path, langs);
  const prefix = lang === langs[0] ? "/" : `/${lang}/`;
  return { path: `${prefix}${b}/`, variant, setCookie };
}

// ------------------------------------------------------------------------------------------------ view cap (T070 F2)
/**
 * Over the monthly view cap: the pointer says so (`vo`), or the views left at the pointer's last refresh (`vl`, null =
 * no cap) are used up by this isolate's own count since then (`localN`).
 */
export function viewCapOver(vo: boolean | undefined, vl: number | null | undefined, localN: number): boolean {
  if (vo === true) return true;
  if (typeof vl !== "number") return false;
  return vl - localN <= 0;
}

// ------------------------------------------------------------------------------------------------ next free slot (spec 026 gaps)
/** One doctor's first free moment in a `booking_slots` answer: the first day with a time (or a period, or the day
 * itself when the doctor books by day). Null when nothing is free. */
export function firstFree(slots: unknown): { day: string; time?: string } | null {
  const s = slots as { ok?: unknown; days?: unknown } | null;
  if (!s || s.ok !== true || !Array.isArray(s.days)) return null;
  for (const d of s.days as { date?: unknown; times?: unknown; periods?: unknown }[]) {
    if (!d || typeof d.date !== "string" || !DAY.test(d.date)) continue;
    const times = Array.isArray(d.times) ? d.times.filter((t): t is string => typeof t === "string" && /^\d{2}:\d{2}/.test(t)) : [];
    if (times.length) return { day: d.date, time: times[0].slice(0, 5) };
    const periods = Array.isArray(d.periods) ? d.periods as { starts?: unknown }[] : [];
    const p = periods.find((x) => x && typeof x.starts === "string" && /^\d{2}:\d{2}/.test(x.starts));
    if (p) return { day: d.date, time: (p.starts as string).slice(0, 5) };
    if (!Array.isArray(d.times) && !Array.isArray(d.periods)) return { day: d.date };
  }
  return null;
}

/** The `/_api/booking/next` answer from each doctor's first free moment: per doctor, and the earliest of all (`any`). */
export function nextAnswer(per: [string, { day: string; time?: string } | null][]): { ok: true; doctors: Record<string, { day: string; time?: string }>; any: { day: string; time?: string } | null } {
  const doctors: Record<string, { day: string; time?: string }> = {};
  let any: { day: string; time?: string } | null = null;
  for (const [id, x] of per) {
    if (!x) continue;
    doctors[id] = x;
    if (!any || `${x.day} ${x.time ?? "99:99"}` < `${any.day} ${any.time ?? "99:99"}`) any = x;
  }
  return { ok: true, doctors, any };
}

/**
 * The quick web test build of the app on `app.<root>` (tool/publish_webapp.sh): files in R2 under `platform/webapp/`,
 * any path that is not a file falls back to index.html (Flutter routes in the browser).
 */
export const WEBAPP_PREFIX = "platform/webapp/";
export function isWebappHost(host: string, root: string): boolean {
  return host.toLowerCase().replace(/:\d{1,5}$/, "").replace(/\.$/, "") === "app." + root.toLowerCase();
}
export const WEBAPP_TYPES: Record<string, string> = {
  html: "text/html; charset=utf-8", js: "text/javascript; charset=utf-8", mjs: "text/javascript; charset=utf-8",
  css: "text/css; charset=utf-8", json: "application/json", wasm: "application/wasm", map: "application/json",
  png: "image/png", jpg: "image/jpeg", jpeg: "image/jpeg", webp: "image/webp", gif: "image/gif", svg: "image/svg+xml",
  ico: "image/x-icon", ttf: "font/ttf", otf: "font/otf", woff: "font/woff", woff2: "font/woff2",
  txt: "text/plain; charset=utf-8", bin: "application/octet-stream", frag: "text/plain; charset=utf-8",
  "": "application/octet-stream",
};
/** A request path → the R2 key relative to the prefix and its type, or null for names never served. */
export function webappFile(path: string): { file: string; type: string } | null {
  let rest: string;
  try { rest = decodeURIComponent(path.replace(/^\/+/, "")); } catch { return null; }
  const file = rest === "" ? "index.html" : rest;
  if (file.length > 300 || file.includes("..") || file.split("/").some((seg) => seg === "" || seg.startsWith("."))) return null;
  const last = file.slice(file.lastIndexOf("/") + 1);
  const dot = last.lastIndexOf(".");
  const ext = dot > 0 ? last.slice(dot + 1).toLowerCase() : "";
  const type = WEBAPP_TYPES[ext];
  return type ? { file, type } : null;
}
