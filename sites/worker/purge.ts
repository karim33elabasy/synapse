// Infra round: removing what a deleted clinic left on Cloudflare (R2 objects, KV keys) and finding what nobody owns.
//
//   POST https://static.<root>/_internal/purge     {clinic_id}  → {ok, complete, deleted: {clinic, sites, media}, kv}
//   POST https://static.<root>/_internal/orphans   {}           → {clinic: [org ids], sites: [labels], media: [labels]}
//
// Both need `Authorization: Bearer <token>`: a 5-minute token platform-admin stores (SHA-256 only) in
// platform_worker_tokens and the database confirms (sites-public `worker_token`), or the Worker secret PURGE_SECRET (for
// hand runs). Even with a valid caller nothing can be deleted that the database has not
// recorded: the Worker asks sites-public (its own shared secret, `x-sites-secret`) for the clinic's plan
// (`r2_cleanup_plan`): the clinic's file prefix `clinic/<id>/` only once the clinic row is gone, and its site labels /
// custom hosts only while no site / domain uses them. Work is cut into pages (R2 list of 1000 keys, then one delete of
// those keys) and stops after a budget; `complete: false` means "call again" (idempotent: a deleted key is not listed
// again). The result is reported with `purge_done` so the database knows what is left; the hourly cron (`scheduled`)
// retries every pending clinic.

export interface PurgeEnv {
  SITES: {
    list(o: { prefix?: string; delimiter?: string; cursor?: string; limit?: number }): Promise<{
      objects: { key: string }[]; truncated: boolean; cursor?: string; delimitedPrefixes?: string[];
    }>;
    delete(keys: string | string[]): Promise<void>;
  };
  SITES_KV: { delete(key: string): Promise<void> };
  PURGE_SECRET?: string;
}

export type SitesPublic = (body: Record<string, unknown>) => Promise<{ status: number; data: Record<string, unknown> }>;

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const LABEL = /^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$/;
const HOST = /^[a-z0-9.-]{4,253}$/;

/** Constant-time check of `Authorization: Bearer <secret>`; no secret configured = never. */
export function purgeAuthOk(header: string | null, secret: string | undefined): boolean {
  if (!secret || secret.length < 32) return false;
  const m = /^Bearer (.{32,200})$/.exec(header ?? "");
  if (!m || m[1].length !== secret.length) return false;
  let d = 0;
  for (let i = 0; i < secret.length; i++) d |= m[1].charCodeAt(i) ^ secret.charCodeAt(i);
  return d === 0;
}

/**
 * The caller: the Worker secret PURGE_SECRET, or a token platform-admin made a moment ago (64 hex; only its SHA-256 is
 * stored, 5 minutes) that the database confirms through sites-public. Token checks are limited per isolate so random
 * guesses cannot turn into a flood of database calls.
 */
let tokenChecks = { minute: 0, n: 0 };
export async function callerOk(header: string | null, env: PurgeEnv, sp: SitesPublic): Promise<boolean> {
  if (purgeAuthOk(header, env.PURGE_SECRET)) return true;
  const m = /^Bearer ([0-9a-f]{64})$/.exec(header ?? "");
  if (!m) return false;
  const minute = Math.floor(Date.now() / 60000);
  if (tokenChecks.minute !== minute) tokenChecks = { minute, n: 0 };
  if (++tokenChecks.n > 30) return false;
  const r = await sp({ action: "worker_token", token: m[1] }).catch(() => null);
  return r?.status === 200 && r.data.ok === true;
}

/** Deletes every key under `prefix`, a page at a time, until done or `budget.pages` is used up. */
export async function deletePrefix(env: PurgeEnv, prefix: string, budget: { pages: number }): Promise<{ n: number; complete: boolean }> {
  let n = 0;
  // Always list from the start: the keys of the page before are gone (a cursor would skip keys).
  while (budget.pages > 0) {
    budget.pages--;
    const r = await env.SITES.list({ prefix, limit: 1000 });
    const keys = r.objects.map((o) => o.key).filter((k) => k.startsWith(prefix));
    if (keys.length) {
      await env.SITES.delete(keys);
      n += keys.length;
    }
    if (!r.truncated) return { n, complete: true };
  }
  return { n, complete: false };
}

export interface PurgeResult {
  ok: boolean;
  complete: boolean;
  nothing?: boolean;
  deleted: { clinic: number; sites: number; media: number };
  kv: number;
}

/** One clinic's plan, carried out as far as the budget allows, and reported back to the database. */
export async function purgeClinic(env: PurgeEnv, sp: SitesPublic, clinicId: string, pages = 40): Promise<PurgeResult> {
  const out: PurgeResult = { ok: true, complete: true, deleted: { clinic: 0, sites: 0, media: 0 }, kv: 0 };
  const plan = await sp({ action: "purge_plan", clinic_id: clinicId });
  if (plan.status !== 200) throw new Error("plan_unavailable");
  const p = plan.data.plan as { clinic?: boolean; labels?: unknown[]; hosts?: unknown[] } | null;
  if (!p) return { ...out, nothing: true };
  const labels = (p.labels ?? []).filter((x): x is string => typeof x === "string" && LABEL.test(x));
  const hosts = (p.hosts ?? []).filter((x): x is string => typeof x === "string" && HOST.test(x));
  const budget = { pages };
  try {
    if (p.clinic === true) {
      const r = await deletePrefix(env, `clinic/${clinicId}/`, budget);
      out.deleted.clinic += r.n;
      out.complete &&= r.complete;
    }
    for (const l of labels) {
      for (const [kind, prefix] of [["sites", `sites/${l}/`], ["media", `media/${l}/`]] as const) {
        const r = await deletePrefix(env, prefix, budget);
        out.deleted[kind] += r.n;
        out.complete &&= r.complete;
      }
      await env.SITES_KV.delete(`site:${l}`);
      out.kv++;
    }
    for (const h of hosts) {
      await env.SITES_KV.delete(`host:${h}`);
      out.kv++;
    }
  } catch (e) {
    out.ok = false;
    out.complete = false;
    await sp({ action: "purge_done", clinic_id: clinicId, result: { ...out.deleted, kv: out.kv }, error: String((e as Error)?.message ?? e).slice(0, 200) }).catch(() => null);
    return out;
  }
  await sp({ action: "purge_done", clinic_id: clinicId, result: { ...out.deleted, kv: out.kv }, error: out.complete ? null : "more" });
  return out;
}

/** Top-level names under a prefix (`clinic/<org>/`, `sites/<label>/`, `media/<label>/`), a few list pages at most. */
async function names(env: PurgeEnv, prefix: string, maxPages = 20): Promise<string[]> {
  const out: string[] = [];
  let cursor: string | undefined;
  for (let i = 0; i < maxPages; i++) {
    const r = await env.SITES.list({ prefix, delimiter: "/", cursor, limit: 1000 });
    for (const d of r.delimitedPrefixes ?? []) out.push(d.slice(prefix.length).replace(/\/$/, ""));
    if (!r.truncated || !r.cursor) break;
    cursor = r.cursor;
  }
  return out;
}

/** Prefixes with no clinic (orgs gone) or no site (labels no site row uses). Pending cleanups are marked. */
export async function orphans(env: PurgeEnv, sp: SitesPublic): Promise<{ clinic: string[]; sites: string[]; media: string[]; pending: string[] }> {
  const orgs = (await names(env, "clinic/")).filter((x) => UUID.test(x));
  const sites = (await names(env, "sites/")).filter((x) => LABEL.test(x));
  const media = (await names(env, "media/")).filter((x) => LABEL.test(x));
  const k = await sp({ action: "known", orgs, labels: [...new Set([...sites, ...media])] });
  if (k.status !== 200) throw new Error("known_unavailable");
  const liveOrgs = new Set((k.data.orgs as string[] | undefined) ?? []);
  const liveLabels = new Set((k.data.labels as string[] | undefined) ?? []);
  return {
    clinic: orgs.filter((o) => !liveOrgs.has(o)),
    sites: sites.filter((l) => !liveLabels.has(l)),
    media: media.filter((l) => !liveLabels.has(l)),
    pending: ((k.data.pending as string[] | undefined) ?? []).filter((x) => UUID.test(x)),
  };
}

/** The `/_internal/*` routes on the static host. */
export async function internalRoute(req: Request, env: PurgeEnv, sp: SitesPublic, path: string): Promise<Response> {
  const json = (status: number, body: unknown) =>
    new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json", "cache-control": "no-store", "X-Robots-Tag": "noindex" } });
  if (req.method !== "POST" || (path !== "/_internal/purge" && path !== "/_internal/orphans")) return json(404, { code: "not_found" });
  if (!(await callerOk(req.headers.get("authorization"), env, sp))) return json(401, { code: "unauthorized" });
  let body: Record<string, unknown> = {};
  try {
    const raw = await req.text();
    if (raw.length > 2048) return json(413, { code: "too_large" });
    body = raw ? JSON.parse(raw) : {};
  } catch {
    return json(400, { code: "invalid_value" });
  }
  try {
    if (path === "/_internal/orphans") return json(200, await orphans(env, sp));
    const id = typeof body.clinic_id === "string" ? body.clinic_id.toLowerCase() : "";
    if (!UUID.test(id)) return json(400, { code: "invalid_value" });
    return json(200, await purgeClinic(env, sp, id));
  } catch (e) {
    console.error(JSON.stringify({ at: "purge", path, error: String((e as Error)?.message ?? e).slice(0, 200) }));
    return json(502, { code: "server_error" });
  }
}

/** The hourly cron: every pending clinic, a share of the budget each. */
export async function purgePending(env: PurgeEnv, sp: SitesPublic): Promise<number> {
  const r = await sp({ action: "purge_pending" });
  const ids = r.status === 200 && Array.isArray(r.data.clinics) ? (r.data.clinics as unknown[]).filter((x): x is string => typeof x === "string" && UUID.test(x)) : [];
  for (const id of ids.slice(0, 5)) await purgeClinic(env, sp, id, 20).catch(() => null);
  return ids.length;
}
