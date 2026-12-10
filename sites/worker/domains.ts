// Infra round: custom domains of clinic sites in the Worker.
//
// A host outside the platform zone (`www.drahmed-clinic.com`) reaches this Worker only through Cloudflare for SaaS
// (a custom hostname of the bondxtech.com zone that Cloudflare itself verified). The Worker still serves it only when
// the database says so: `site_domain_resolve` (sites-public `domain`) answers a site only for a row that is `active`,
// i.e. Cloudflare reported the hostname and its certificate active. The answer is kept in KV `host:<host>`
// ({label, to?, at}) and in isolate memory, refreshed in the background at most once a minute per host; an unknown
// host is looked up at most 30 times a minute per isolate and remembered as "none" for a minute at the edge.
//
// The editor's domain panel (`/_admin/domain`, editor session only) is forwarded to the Edge Function `site-domain`
// with the Worker's secret and the session, like the AI routes (the function holds the Cloudflare API token).

import { domainRefusal } from "../../supabase/functions/_shared/domain_rules.ts";
import { readCookie, sameSite, csrfOk } from "./session.ts";

export { domainRefusal };

/** A host this Worker may serve as a clinic's own domain (shape and block list; the database decides the rest). */
export function customHostOk(h: string): boolean {
  return typeof h === "string" && domainRefusal(h) === null;
}

export interface Mapping {
  label: string;
  /** Set for the www / apex partner: every request answers 301 to this host. */
  to?: string;
}

interface Env {
  SITES_KV: { get(key: string, opts: { type: "json"; cacheTtl?: number }): Promise<unknown>; put(key: string, value: string): Promise<void>; delete(key: string): Promise<void> };
}
type Ctx = { waitUntil(p: Promise<unknown>): void };
type Sp = (body: Record<string, unknown>) => Promise<{ status: number; data: Record<string, unknown> }>;
declare const caches: { default: { match(r: Request): Promise<Response | undefined>; put(r: Request, res: Response): Promise<void> } };

const memo = new Map<string, { m: Mapping | null; until: number }>();
const checked = new Map<string, number>();
let misses = { minute: 0, n: 0 };

function mappingOf(site: unknown): Mapping | null {
  const s = site as { label?: unknown; to?: unknown } | null;
  if (!s || typeof s.label !== "string" || !/^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$/.test(s.label)) return null;
  return { label: s.label, ...(typeof s.to === "string" && customHostOk(s.to) ? { to: s.to } : {}) };
}

async function lookup(env: Env, sp: Sp, host: string): Promise<Mapping | null | undefined> {
  const r = await sp({ action: "domain", host });
  if (r.status !== 200) return undefined; // unknown: keep what we had
  const m = mappingOf(r.data.site);
  if (m) await env.SITES_KV.put(`host:${host}`, JSON.stringify({ ...m, at: Date.now() }));
  else await env.SITES_KV.delete(`host:${host}`);
  return m;
}

/** The site a custom host serves, or null (never a site for a host the database has not marked active). */
export async function resolveCustom(env: Env, ctx: Ctx, sp: Sp, host: string): Promise<Mapping | null> {
  if (!customHostOk(host)) return null;
  const now = Date.now();
  const hit = memo.get(host);
  if (hit && hit.until > now) return hit.m;
  const kv = (await env.SITES_KV.get(`host:${host}`, { type: "json", cacheTtl: 60 })) as (Mapping & { at?: number }) | null;
  let m = kv ? mappingOf(kv) : null;
  if (m) {
    // Known: serve from KV, refresh in the background once a minute (a removed domain stops within about a minute).
    if ((checked.get(host) ?? 0) < now - 60_000) {
      checked.set(host, now);
      if (checked.size > 5000) checked.clear();
      ctx.waitUntil(lookup(env, sp, host).then((x) => { if (x !== undefined) memo.set(host, { m: x, until: Date.now() + 10_000 }); }).catch(() => {}));
    }
  } else {
    // Unknown: one database question per host and minute at the edge, and at most 30 a minute per isolate.
    const marker = new Request(`https://${host}/__host_none`);
    if (await caches.default.match(marker)) m = null;
    else {
      const minute = Math.floor(now / 60000);
      if (misses.minute !== minute) misses = { minute, n: 0 };
      if (++misses.n > 30) return null;
      const x = await lookup(env, sp, host).catch(() => undefined);
      m = x ?? null;
      if (!m) ctx.waitUntil(caches.default.put(marker, new Response("1", { headers: { "cache-control": "public, max-age=60" } })).catch(() => {}));
    }
  }
  if (memo.size > 5000) memo.clear();
  memo.set(host, { m, until: now + 10_000 });
  return m;
}

// ------------------------------------------------------------------------------------------------ editor panel
/** Editor routes of the domain panel. */
export const DOMAIN_ROUTES = ["/_admin/domain", "/_admin/domain/check", "/_admin/domain/remove", "/_admin/domain/settings"];

interface EdEnv {
  SUPABASE_URL: string;
  SITES_SECRET: string;
}

/**
 * `GET /_admin/domain` (status), `POST /_admin/domain {host, alt?}` (connect), `POST /_admin/domain/check`,
 * `POST /_admin/domain/remove`, `POST /_admin/domain/settings {redirect_subdomain}`: editor session (cookie + x-csrf,
 * same site) only; forwarded to `site-domain`, which checks the session and `sites.publish` in SQL.
 */
export async function domainRoute(req: Request, env: EdEnv, host: string, path: string): Promise<Response> {
  const res = (status: number, body: unknown) =>
    new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json", "cache-control": "no-store, no-transform", "X-Robots-Tag": "noindex, nofollow" } });
  const token = readCookie(req.headers.get("cookie"));
  if (!token) return res(401, { code: "unauthorized" });
  if (!sameSite(req, host) || !(await csrfOk(env.SITES_SECRET, token, req.headers.get("x-csrf")))) return res(403, { code: "csrf" });
  const action = path === "/_admin/domain" ? (req.method === "GET" ? "status" : req.method === "POST" ? "add" : null)
    : req.method === "POST" ? path.slice("/_admin/domain/".length) : null;
  if (!action) return res(404, { code: "not_found" });
  let body: Record<string, unknown> = {};
  if (req.method === "POST") {
    const raw = await req.text();
    if (raw.length > 2048) return res(413, { code: "too_large" });
    try {
      body = raw ? JSON.parse(raw) : {};
    } catch {
      return res(400, { code: "invalid_value" });
    }
    if (!body || typeof body !== "object" || Array.isArray(body)) return res(400, { code: "invalid_value" });
  }
  const keep = { action, host: body.host, alt: body.alt, redirect_subdomain: body.redirect_subdomain };
  const r = await fetch(`${env.SUPABASE_URL}/functions/v1/site-domain`, {
    method: "POST",
    headers: { "content-type": "application/json", "x-sites-secret": env.SITES_SECRET, "x-editor-session": token, "x-site-host": host },
    body: JSON.stringify(keep),
  }).catch(() => null);
  if (!r) return res(502, { code: "server_error" });
  const data = await r.json().catch(() => ({ code: "server_error" }));
  return res(r.status >= 200 && r.status < 600 ? r.status : 502, data && typeof data === "object" ? data : { code: "server_error" });
}
