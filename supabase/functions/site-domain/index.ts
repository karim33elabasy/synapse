// site-domain (infra round): a clinic site's own domain through Cloudflare for SaaS custom hostnames.
// Deployed with verify_jwt off. Two doors:
//   - the Worker (editor panel `/_admin/domain*`): header x-sites-secret (checked by SQL with the session),
//     x-editor-session, x-site-host -> SQL site_domain_door (session + sites.publish);
//   - the app: Authorization: Bearer <member JWT> and {org_id} -> SQL site_domain_member (sites.publish).
//   - the Worker's hourly cron: x-sites-secret only, action recheck_all.
// Actions: status | add {host, alt} | check | remove | settings {redirect_subdomain} | recheck_all.
// The Cloudflare token is the Edge secret CLOUDFLARE_API_TOKEN; without it (or while SSL for SaaS is off on the zone)
// every answer carries {available:false, reason} and nothing is created. A host is never served before Cloudflare
// reports the hostname and its certificate active (site_domain_resolve reads status = 'active' only).
// Limits: 5 connect attempts a day and 30 checks an hour per clinic; one domain per site; a host used by any site
// (or its partner) is refused; platform / IP / reserved names are refused (_shared/domain_rules.ts).
import { createClient } from "npm:@supabase/supabase-js@2";
import { withCors } from "../_shared/cors.ts";
import { cleanDomain, domainRefusal, partnerHost } from "../_shared/domain_rules.ts";
import { cfConfig, createHostname, deleteHostname, getHostname, recordsOf, statusOf, turnstileDomains, unavailable } from "../_shared/cf_saas.ts";
import type { DnsRecord } from "../_shared/cf_saas.ts";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const SESSION = /^[0-9a-f]{64}$/;
const HOST = /^[a-z0-9.-]{4,120}$/;
const ADDS_PER_DAY = 5;
const CHECKS_PER_HOUR = 30;

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json", "cache-control": "no-store" } });

class Refusal extends Error {
  constructor(public status: number, public code: string, public extra: Record<string, unknown> = {}) {
    super(code);
  }
}

type Admin = ReturnType<typeof createClient>;
interface Door { org_id: string; site_id: string; subdomain: string; user_id: string | null }

const SQL_CODES: Record<string, number> = { unauthorized: 401, not_allowed: 403, not_found: 404, needs_site: 404 };
function sqlRefusal(msg: string | undefined): Refusal {
  const m = /^[a-z_]+/.exec(msg ?? "")?.[0] ?? "";
  return m in SQL_CODES ? new Refusal(SQL_CODES[m], m) : new Refusal(500, "server_error");
}

async function doorFor(req: Request, body: Record<string, unknown>, url: string, anon: string): Promise<Door> {
  const secret = req.headers.get("x-sites-secret");
  if (secret !== null) {
    const session = req.headers.get("x-editor-session") ?? "";
    const host = (req.headers.get("x-site-host") ?? "").toLowerCase();
    if (secret.length < 32 || secret.length > 200 || !SESSION.test(session) || !HOST.test(host)) throw new Refusal(401, "unauthorized");
    const r = await fetch(`${url}/rest/v1/rpc/site_domain_door`, {
      method: "POST",
      headers: { apikey: anon, "content-type": "application/json", "x-sites-secret": secret },
      body: JSON.stringify({ p_session: session, p_host: host }),
    });
    const data = await r.json().catch(() => null);
    if (!r.ok) throw sqlRefusal((data as { message?: string } | null)?.message);
    return data as Door;
  }
  const auth = req.headers.get("authorization") ?? "";
  if (!/^Bearer [A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$/.test(auth)) throw new Refusal(401, "unauthorized");
  if (typeof body.org_id !== "string" || !UUID.test(body.org_id)) throw new Refusal(400, "invalid_input");
  const caller = createClient(url, anon, { global: { headers: { Authorization: auth } }, auth: { persistSession: false, autoRefreshToken: false } });
  const { data, error } = await caller.rpc("site_domain_member", { p_org: body.org_id });
  if (error) throw sqlRefusal(error.message);
  return data as Door;
}

/** The worker cron door: only the shared secret (checked by SQL sites_secret_ok). */
async function workerOnly(admin: Admin, req: Request): Promise<boolean> {
  const s = req.headers.get("x-sites-secret") ?? "";
  if (s.length < 32 || s.length > 200 || req.headers.get("x-editor-session")) return false;
  const { data } = await admin.rpc("sites_secret_ok", { p_secret: s });
  return data === true;
}

// deno-lint-ignore no-explicit-any
type Row = Record<string, any>;

function view(row: Row | null) {
  if (!row) return null;
  return {
    host: row.host, alt_host: row.alt_host, status: row.status, ssl_status: row.ssl_status, alt_status: row.alt_status,
    records: row.records ?? [], redirect_subdomain: row.redirect_subdomain, last_error: row.last_error,
    created_at: row.created_at, checked_at: row.checked_at, activated_at: row.activated_at,
  };
}

async function event(admin: Admin, org: string, action: string, host: string | null) {
  await admin.from("site_domain_events").insert({ org_id: org, action, host });
}
async function countSince(admin: Admin, org: string, action: string, ms: number): Promise<number> {
  const { count } = await admin.from("site_domain_events").select("id", { count: "exact", head: true })
    .eq("org_id", org).eq("action", action).gte("at", new Date(Date.now() - ms).toISOString());
  return count ?? 0;
}

/** Asks Cloudflare for the row's hostname(s) and stores what it says. */
async function check(admin: Admin, row: Row): Promise<Row> {
  const c = cfConfig((k) => Deno.env.get(k));
  const patch: Row = { checked_at: new Date().toISOString() };
  let records: DnsRecord[] = [];
  if (row.cf_id) {
    const g = await getHostname(c, row.cf_id);
    if (g.ok) {
      const s = statusOf(g.result);
      patch.status = s.status;
      patch.ssl_status = s.ssl;
      patch.ownership_status = s.ownership;
      patch.last_error = s.error;
      records = recordsOf(row.host, g.result, c.fallback);
      if (s.status === "active" && row.status !== "active") patch.activated_at = new Date().toISOString();
    } else if (g.status === 404) {
      patch.status = "failed";
      patch.last_error = "hostname_missing_at_cloudflare";
    } else {
      patch.last_error = "cloudflare_unreachable";
    }
  }
  if (row.alt_cf_id) {
    const g = await getHostname(c, row.alt_cf_id);
    if (g.ok) {
      patch.alt_status = statusOf(g.result).status;
      records = [...records, ...recordsOf(row.alt_host, g.result, c.fallback)];
    }
  }
  if (records.length) patch.records = records;
  const { data } = await admin.from("site_domains").update(patch).eq("id", row.id).select().single();
  const next = (data ?? { ...row, ...patch }) as Row;
  // Newly active: the form widget must accept the domain (Turnstile checks the page's host).
  if (next.status === "active" && row.status !== "active") {
    const ok = await turnstileDomains(c, [next.host, ...(next.alt_host ? [next.alt_host] : [])], []);
    if (!ok) await admin.from("site_domains").update({ last_error: "turnstile_domain_not_added" }).eq("id", row.id);
  }
  return next;
}

Deno.serve(withCors(async (req: Request) => {
  try {
    if (req.method !== "POST") return json(405, { code: "method_not_allowed" });
    const url = Deno.env.get("SUPABASE_URL")!;
    const anon = Deno.env.get("SUPABASE_ANON_KEY")!;
    const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false, autoRefreshToken: false } });
    const raw = await req.text();
    if (raw.length > 4096) return json(413, { code: "too_large" });
    let body: Record<string, unknown>;
    try {
      const v = JSON.parse(raw || "{}");
      if (!v || typeof v !== "object" || Array.isArray(v)) throw new Error();
      body = v;
    } catch {
      return json(400, { code: "invalid_input" });
    }
    const action = String(body.action ?? "");
    const c = cfConfig((k) => Deno.env.get(k));

    if (action === "recheck_all") {
      if (!(await workerOnly(admin, req))) return json(404, { code: "not_found" });
      if (await unavailable(c)) return json(200, { checked: 0 });
      const { data: rows } = await admin.from("site_domains").select("*").eq("status", "pending")
        .gte("created_at", new Date(Date.now() - 14 * 86_400_000).toISOString())
        .or(`checked_at.is.null,checked_at.lt.${new Date(Date.now() - 10 * 60_000).toISOString()}`).limit(20);
      for (const r of rows ?? []) await check(admin, r as Row).catch(() => null);
      return json(200, { checked: (rows ?? []).length });
    }

    const door = await doorFor(req, body, url, anon);
    const { data: current } = await admin.from("site_domains").select("*").eq("site_id", door.site_id).maybeSingle();
    const why = await unavailable(c);
    const base = { available: why === null, ...(why ? { reason: why } : {}), fallback: c.fallback, subdomain: door.subdomain };

    if (action === "status") return json(200, { ...base, domain: view(current as Row | null) });

    if (action === "settings") {
      if (!current) throw new Refusal(404, "no_domain");
      if (typeof body.redirect_subdomain !== "boolean") throw new Refusal(400, "invalid_input");
      const { data } = await admin.from("site_domains").update({ redirect_subdomain: body.redirect_subdomain }).eq("id", current.id).select().single();
      return json(200, { ...base, domain: view(data as Row) });
    }

    if (action === "check") {
      if (!current) throw new Refusal(404, "no_domain");
      if (why) return json(200, { ...base, domain: view(current as Row) });
      if (await countSince(admin, door.org_id, "check", 3600_000) >= CHECKS_PER_HOUR) throw new Refusal(429, "rate_limited");
      await event(admin, door.org_id, "check", current.host);
      return json(200, { ...base, domain: view(await check(admin, current as Row)) });
    }

    if (action === "remove") {
      if (!current) return json(200, { ...base, domain: null });
      const ids = [current.cf_id, current.alt_cf_id].filter((x): x is string => typeof x === "string");
      for (const id of ids) {
        if (!(await deleteHostname(c, id))) {
          await admin.from("site_domains").update({ last_error: "cloudflare_delete_failed" }).eq("id", current.id);
          throw new Refusal(502, "cloudflare_error");
        }
      }
      if (current.status === "active") await turnstileDomains(c, [], [current.host, ...(current.alt_host ? [current.alt_host] : [])]).catch(() => false);
      await admin.from("site_domains").delete().eq("id", current.id);
      await event(admin, door.org_id, "remove", current.host);
      return json(200, { ...base, domain: null });
    }

    if (action === "add") {
      if (current) throw new Refusal(409, "domain_exists");
      const host = cleanDomain(body.host);
      if (!host) throw new Refusal(400, "invalid_domain");
      const refusal = domainRefusal(host);
      if (refusal) throw new Refusal(400, refusal);
      const alt = body.alt === true ? partnerHost(host) : null;
      if (alt && domainRefusal(alt)) throw new Refusal(400, "invalid_domain");
      if (why) throw new Refusal(409, "not_available", { reason: why });
      if (await countSince(admin, door.org_id, "add", 86_400_000) >= ADDS_PER_DAY) throw new Refusal(429, "rate_limited");
      const hosts = [host, ...(alt ? [alt] : [])];
      const { data: taken } = await admin.from("site_domains").select("id").or(hosts.flatMap((h) => [`host.eq.${h}`, `alt_host.eq.${h}`]).join(",")).limit(1);
      if (taken && taken.length) throw new Refusal(409, "domain_taken");
      await event(admin, door.org_id, "add", host);
      const a = await createHostname(c, host);
      if (!a.ok) {
        const dup = a.errors.some((e) => e.code === 1406 || /already exists/i.test(e.message));
        throw new Refusal(dup ? 409 : 502, dup ? "domain_taken" : "cloudflare_error");
      }
      let altId: string | null = null;
      let records = recordsOf(host, a.result, c.fallback);
      if (alt) {
        const b = await createHostname(c, alt);
        if (b.ok) {
          altId = b.result?.id ?? null;
          records = [...records, ...recordsOf(alt, b.result, c.fallback)];
        }
      }
      const s = statusOf(a.result);
      const { data, error } = await admin.from("site_domains").insert({
        org_id: door.org_id, site_id: door.site_id, host, cf_id: a.result?.id ?? null, status: s.status === "active" ? "pending" : s.status,
        ssl_status: s.ssl, ownership_status: s.ownership, records, alt_host: altId ? alt : null, alt_cf_id: altId,
        alt_status: altId ? "pending" : null, created_by: door.user_id, last_error: null,
      }).select().single();
      if (error) {
        // Nothing half-made: the hostnames go again.
        await deleteHostname(c, a.result?.id ?? "");
        if (altId) await deleteHostname(c, altId);
        throw new Refusal(409, "domain_taken");
      }
      return json(200, { ...base, domain: view(data as Row) });
    }

    throw new Refusal(400, "invalid_input");
  } catch (e) {
    if (e instanceof Refusal) return json(e.status, { code: e.code, ...e.extra });
    console.error(JSON.stringify({ at: "site-domain", error: String((e as Error)?.message ?? e).slice(0, 200) }));
    return json(500, { code: "server_error" });
  }
}));
