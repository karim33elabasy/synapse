// Cloudflare for SaaS (custom hostnames) for clinic sites' own domains (infra round). Used by the Edge Functions
// `site-domain` (owner flow) and `platform-admin` (console list / remove, clinic deletion). The API token is the Edge
// secret CLOUDFLARE_API_TOKEN (permissions: Zone > SSL and Certificates: Edit and Zone > Custom Hostnames: Edit on
// bondxtech.com; Account > Turnstile: Edit to add a domain to the form widget). It is never logged or returned.
// Pure fetch calls; ASCII only.

export const CF_API = "https://api.cloudflare.com/client/v4";
export const DEFAULT_ZONE = "0f4e1d5e8084b6931206f53ac81274ea"; // bondxtech.com (an id, not a secret)
export const DEFAULT_ACCOUNT = "cbf77a24d561a0fe931f1b47d1d0c902";
export const DEFAULT_FALLBACK = "sites.bondxtech.com";
export const TURNSTILE_SITE_KEY = "0x4AAAAAAGbFWNCFNmWycpKV"; // public site key of widget "synapse-sites"

export interface CfConfig {
  token: string | null;
  zone: string;
  account: string;
  fallback: string;
}

export function cfConfig(env: (k: string) => string | undefined): CfConfig {
  const t = env("CLOUDFLARE_API_TOKEN");
  return {
    token: t && t.length >= 20 ? t : null,
    zone: env("CLOUDFLARE_ZONE_ID") || DEFAULT_ZONE,
    account: env("CLOUDFLARE_ACCOUNT_ID") || DEFAULT_ACCOUNT,
    fallback: env("CLOUDFLARE_FALLBACK_ORIGIN") || DEFAULT_FALLBACK,
  };
}

export interface CfAnswer {
  ok: boolean;
  status: number;
  // deno-lint-ignore no-explicit-any
  result: any;
  errors: { code: number; message: string }[];
}

export async function cf(c: CfConfig, method: string, path: string, body?: unknown, fetcher: typeof fetch = fetch): Promise<CfAnswer> {
  if (!c.token) return { ok: false, status: 0, result: null, errors: [{ code: 0, message: "token_missing" }] };
  const ctl = new AbortController();
  const t = setTimeout(() => ctl.abort(), 10_000);
  try {
    const r = await fetcher(`${CF_API}${path}`, {
      method,
      headers: { authorization: `Bearer ${c.token}`, "content-type": "application/json" },
      body: body === undefined ? undefined : JSON.stringify(body),
      signal: ctl.signal,
    });
    const d = await r.json().catch(() => ({}));
    return { ok: r.ok && d.success !== false, status: r.status, result: d.result ?? null, errors: Array.isArray(d.errors) ? d.errors : [] };
  } catch {
    return { ok: false, status: 0, result: null, errors: [{ code: 0, message: "network" }] };
  } finally {
    clearTimeout(t);
  }
}

/** Why custom domains cannot be offered now (null = they can). Cloudflare answers 1404 / 1456 while SSL for SaaS is
 * not enabled on the zone, 9109 / 10000 when the token lacks the permission. */
export type Unavailable = "token_missing" | "saas_not_enabled" | "token_permission" | "cloudflare_error";
let availMemo: { at: number; v: Unavailable | null } | null = null;
export async function unavailable(c: CfConfig, fetcher: typeof fetch = fetch): Promise<Unavailable | null> {
  if (!c.token) return "token_missing";
  if (availMemo && Date.now() - availMemo.at < 10 * 60_000) return availMemo.v;
  const r = await cf(c, "GET", `/zones/${c.zone}/custom_hostnames?per_page=1`, undefined, fetcher);
  const codes = r.errors.map((e) => e.code);
  const v: Unavailable | null = r.ok ? null
    : codes.some((x) => x === 1404 || x === 1456) ? "saas_not_enabled"
    : codes.some((x) => x === 9109 || x === 10000) || r.status === 403 ? "token_permission"
    : "cloudflare_error";
  if (v !== "cloudflare_error") availMemo = { at: Date.now(), v };
  return v;
}

/** A new custom hostname with TXT validation (the owner can add every record before pointing the CNAME). */
export function createHostname(c: CfConfig, host: string, fetcher: typeof fetch = fetch): Promise<CfAnswer> {
  return cf(c, "POST", `/zones/${c.zone}/custom_hostnames`, {
    hostname: host,
    ssl: { method: "txt", type: "dv", settings: { min_tls_version: "1.2" } },
  }, fetcher);
}
export const getHostname = (c: CfConfig, id: string, fetcher: typeof fetch = fetch) =>
  cf(c, "GET", `/zones/${c.zone}/custom_hostnames/${encodeURIComponent(id)}`, undefined, fetcher);
export async function deleteHostname(c: CfConfig, id: string, fetcher: typeof fetch = fetch): Promise<boolean> {
  const r = await cf(c, "DELETE", `/zones/${c.zone}/custom_hostnames/${encodeURIComponent(id)}`, undefined, fetcher);
  return r.ok || r.status === 404;
}

export interface DnsRecord {
  type: "CNAME" | "TXT";
  name: string;
  value: string;
  why: "route" | "ownership" | "certificate";
}

/** The records the owner adds at the registrar for one custom hostname answer. */
export function recordsOf(host: string, result: unknown, fallback: string): DnsRecord[] {
  // deno-lint-ignore no-explicit-any
  const r = (result ?? {}) as any;
  const out: DnsRecord[] = [{ type: "CNAME", name: host, value: fallback, why: "route" }];
  const ov = r.ownership_verification;
  if (ov && typeof ov.name === "string" && typeof ov.value === "string") out.push({ type: "TXT", name: ov.name, value: ov.value, why: "ownership" });
  const vr = Array.isArray(r.ssl?.validation_records) ? r.ssl.validation_records : [];
  for (const v of vr) {
    if (typeof v?.txt_name === "string" && typeof v?.txt_value === "string") out.push({ type: "TXT", name: v.txt_name, value: v.txt_value, why: "certificate" });
  }
  return out;
}

/** Our status from Cloudflare's: active only when the hostname and its certificate are both active. */
export function statusOf(result: unknown): { status: "pending" | "active" | "failed"; ssl: string | null; ownership: string | null; error: string | null } {
  // deno-lint-ignore no-explicit-any
  const r = (result ?? {}) as any;
  const ssl = typeof r.ssl?.status === "string" ? r.ssl.status : null;
  const own = typeof r.status === "string" ? r.status : null;
  const errs = [...(Array.isArray(r.verification_errors) ? r.verification_errors : []), ...(Array.isArray(r.ssl?.validation_errors) ? r.ssl.validation_errors.map((e: { message?: string }) => e?.message) : [])]
    .filter((x) => typeof x === "string").join("; ").slice(0, 300) || null;
  if (own === "active" && ssl === "active") return { status: "active", ssl, ownership: own, error: null };
  if (own && ["blocked", "moved", "deleted"].includes(own)) return { status: "failed", ssl, ownership: own, error: errs ?? own };
  return { status: "pending", ssl, ownership: own, error: errs };
}

/** Adds / removes hosts on the form widget's allowed domains (best effort; false when the token cannot). */
export async function turnstileDomains(c: CfConfig, add: string[], remove: string[], fetcher: typeof fetch = fetch): Promise<boolean> {
  const path = `/accounts/${c.account}/challenges/widgets/${TURNSTILE_SITE_KEY}`;
  const g = await cf(c, "GET", path, undefined, fetcher);
  if (!g.ok || !g.result) return false;
  const cur: string[] = Array.isArray(g.result.domains) ? g.result.domains : [];
  const next = [...new Set([...cur.filter((d) => !remove.includes(d)), ...add])];
  if (next.length === cur.length && next.every((d) => cur.includes(d))) return true;
  const p = await cf(c, "PUT", path, { name: g.result.name, mode: g.result.mode, domains: next, bot_fight_mode: g.result.bot_fight_mode ?? false, region: g.result.region ?? "world" }, fetcher);
  return p.ok;
}
