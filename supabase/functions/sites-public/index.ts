// sites-public (spec 024, T010; contracts/worker-http.md): the Cloudflare Worker's only door to the database.
// Deployed with verify_jwt off: the caller is the Worker, not a person. It proves itself with the shared secret in
// the header `x-sites-secret`; only its SHA-256 is stored (site_secrets 'worker'), checked by sites_secret_ok. A
// wrong or missing secret answers 404, like an unknown path.
//
// POST { "action": "resolve", "host" }                         → site_resolve(host)        → { site } (null = none)
// POST { "action": "form", "host", "payload", "ip_hash", "ua" } → site_form_submit(…)       → { ok } | { ok:false, code }
// POST { "action": "stats", "rows": [{ host, page, day, visits, form_opens }] } → site_stats_add(rows) → { rows }
// POST { "action": "booking_options", "host" }                  → site_booking_options(host) (spec 024 US9)
// POST { "action": "booking_slots", "host", "doctor_id", "branch_id"?, "item_id"?, "from"?, "to"? }
//                                                               → site_booking_slots(…)
// POST { "action": "book", "host", "payload", "ip_hash", "ua" }  → site_book(…) → { ok, kind, day, time | period, … }
//                                                                 (payload.urgent "1": the urgent visit today, US10)
// POST { "action": "qr", "host", "code", "count" }               → site_qr_hit(…) → { hit: {path, campaign} | null }
//                                                                 (spec 024 US6: `/q/<code>`; count false for crawlers)
// POST { "action": "wa_code", "host", "page", "campaign" }        → site_wa_code(…) → { ok, wa } (US6 T043: the
//                                                                 WhatsApp code of a page for a campaign)
// POST { "action": "domain", "host" }                            → site_domain_resolve(host) → { site: {label, host, to?} | null }
// POST { "action": "purge_pending" }                              → r2_cleanup_pending(10)    → { clinics: [uuid] }
// POST { "action": "purge_plan", "clinic_id" }                    → r2_cleanup_plan(id)       → { plan | null }
// POST { "action": "purge_done", "clinic_id", "result", "error" } → r2_cleanup_done(…)       → { ok }
// POST { "action": "known", "orgs", "labels" }                    → r2_known(…) (orphan check) → { orgs, labels, pending }
// POST { "action": "worker_token", "token" }                      → platform_worker_token_ok(…) → { ok } (platform-admin's
//                                                                 5-minute token for the Worker's /_internal routes)
//                                                                 (infra round, migration 20270580010000)
//
// The site and the clinic are always resolved by SQL from the host name (SEC-002): any org_id / site_id a caller
// sends is never read here and is dropped by SQL. Bodies over 8 KB (64 KB for stats) are refused before parsing
// (SEC-007); only the listed keys are forwarded; errors are codes only, never database messages.
import { createClient } from "npm:@supabase/supabase-js@2";

const MAX_BODY = 8 * 1024;
const MAX_STATS_BODY = 64 * 1024;
const HOST = /^[a-z0-9.-]{4,120}(:[0-9]{1,5})?$/i;
const IP_HASH = /^[0-9a-f]{16,64}$/;
const FORM_KEYS = [
  "page", "name", "phone", "doctor_id", "item_id", "day", "note", "consent",
  "utm_source", "utm_medium", "utm_campaign", "utm_content", "fbclid", "gclid", "ad_id", "ref_host",
  // US6: the browser's event id, shared with the pixel's generic event (Conversions API dedup; SQL keeps a UUID only).
  "event_id",
  // Spec 030: the visit is for someone else on this phone.
  "for_other", "relation", "booker",
];
const QR_CODE = /^[a-z0-9]{6}$/;

// Online booking (US9): the keys site_book reads; strings only, each with its own limit (SQL checks again).
const BOOK_LIMITS: Record<string, number> = {
  page: 40, idem: 64, name: 80, phone: 30, consent: 40, note: 300, doctor_id: 36, branch_id: 36, item_id: 36,
  period_id: 36, day: 10, time: 5, utm_source: 100, utm_medium: 100, utm_campaign: 100, utm_content: 100,
  fbclid: 300, gclid: 300, ad_id: 30, ref_host: 100,
  for_other: 1, relation: 10, booker: 80,
  // US10: "1" = the urgent visit today (spec 024 T063); SQL decides whether it is offered.
  urgent: 1,
};
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const DAY = /^\d{4}-\d{2}-\d{2}$/;
const optUuid = (v: unknown) => (typeof v === "string" && UUID.test(v) ? v : null);
const optDay = (v: unknown) => (typeof v === "string" && DAY.test(v) ? v : null);

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json", "cache-control": "no-store" },
  });
const notFound = () => json(404, { code: "not_found" });

/** A good secret is remembered for a minute so a burst of requests costs one check. */
let okUntil = 0;
let okDigest = "";

async function sha256(text: string): Promise<string> {
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return Array.from(new Uint8Array(buf), (b) => b.toString(16).padStart(2, "0")).join("");
}

Deno.serve(async (req: Request) => {
  try {
    if (req.method !== "POST") return notFound();
    const secret = req.headers.get("x-sites-secret") ?? "";
    if (secret.length < 32 || secret.length > 200) return notFound();

    const declared = Number(req.headers.get("content-length") ?? "0");
    if (declared > MAX_STATS_BODY) return json(413, { code: "too_large" });
    const raw = await req.text();
    if (raw.length > MAX_STATS_BODY) return json(413, { code: "too_large" });

    const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const digest = await sha256(secret);
    if (!(digest === okDigest && Date.now() < okUntil)) {
      const { data: ok, error } = await admin.rpc("sites_secret_ok", { p_secret: secret });
      if (error || ok !== true) return notFound();
      okDigest = digest;
      okUntil = Date.now() + 60_000;
    }

    let body: Record<string, unknown>;
    try {
      const parsed = JSON.parse(raw);
      if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return json(400, { code: "invalid" });
      body = parsed as Record<string, unknown>;
    } catch {
      return json(400, { code: "invalid" });
    }
    const action = body.action;
    if (action !== "stats" && raw.length > MAX_BODY) return json(413, { code: "too_large" });

    if (action === "resolve") {
      const host = typeof body.host === "string" ? body.host : "";
      if (!HOST.test(host)) return json(200, { site: null });
      const { data, error } = await admin.rpc("site_resolve", { p_host: host });
      if (error) return json(500, { code: "server_error" });
      return json(200, { site: data ?? null });
    }

    if (action === "qr") {
      const host = typeof body.host === "string" ? body.host : "";
      const code = typeof body.code === "string" ? body.code : "";
      if (!HOST.test(host) || !QR_CODE.test(code)) return json(200, { hit: null });
      const { data, error } = await admin.rpc("site_qr_hit", { p_host: host, p_code: code, p_count: body.count !== false });
      if (error) return json(500, { code: "server_error" });
      return json(200, { hit: data ?? null });
    }

    if (action === "wa_code") {
      const host = typeof body.host === "string" ? body.host : "";
      const page = typeof body.page === "string" ? body.page : "";
      const campaign = typeof body.campaign === "string" ? body.campaign : "";
      if (!HOST.test(host) || !/^(|[a-z0-9-]{1,40})$/.test(page) || !/^[A-Za-z0-9._-]{1,60}$/.test(campaign)) {
        return json(200, { ok: false, code: "invalid" });
      }
      const { data, error } = await admin.rpc("site_wa_code", { p_host: host, p_page: page, p_campaign: campaign });
      if (error) return json(500, { code: "server_error" });
      const code = (data as { code?: unknown } | null)?.code;
      return json(200, { ok: true, wa: typeof code === "string" ? code : null });
    }

    if (action === "form") {
      const host = typeof body.host === "string" ? body.host : "";
      const ipHash = typeof body.ip_hash === "string" ? body.ip_hash : "";
      const p = body.payload;
      if (!HOST.test(host) || !IP_HASH.test(ipHash) || !p || typeof p !== "object" || Array.isArray(p)) {
        return json(200, { ok: false, code: "invalid" });
      }
      // Only the contract's fields go on; strings and numbers only, each cut to a safe length (SQL checks again).
      const payload: Record<string, string | number> = {};
      for (const k of FORM_KEYS) {
        const v = (p as Record<string, unknown>)[k];
        if (typeof v === "string") payload[k] = v.slice(0, 600);
        else if (typeof v === "number" && Number.isFinite(v)) payload[k] = v;
      }
      const ua = typeof body.ua === "string" ? body.ua.slice(0, 200) : null;
      const { data, error } = await admin.rpc("site_form_submit", {
        p_host: host,
        p_payload: payload,
        p_ip_hash: ipHash,
        p_ua: ua,
      });
      if (error || !data || typeof data !== "object") return json(500, { ok: false, code: "server_error" });
      const answer = data as { ok?: boolean; code?: string };
      return json(answer.ok ? 200 : answer.code === "limited" ? 429 : 200, answer);
    }

    if (action === "booking_options") {
      const host = typeof body.host === "string" ? body.host : "";
      if (!HOST.test(host)) return json(200, { ok: false, code: "not_found" });
      const { data, error } = await admin.rpc("site_booking_options", { p_host: host });
      if (error || !data) return json(500, { ok: false, code: "server_error" });
      return json(200, data);
    }

    if (action === "booking_slots") {
      const host = typeof body.host === "string" ? body.host : "";
      const doctor = optUuid(body.doctor_id);
      if (!HOST.test(host) || !doctor) return json(200, { ok: false, code: "invalid" });
      if ((body.branch_id != null && !optUuid(body.branch_id)) || (body.item_id != null && !optUuid(body.item_id)) ||
        (body.from != null && !optDay(body.from)) || (body.to != null && !optDay(body.to))) {
        return json(200, { ok: false, code: "invalid" });
      }
      const { data, error } = await admin.rpc("site_booking_slots", {
        p_host: host,
        p_doctor: doctor,
        p_branch: optUuid(body.branch_id),
        p_item: optUuid(body.item_id),
        p_from: optDay(body.from),
        p_to: optDay(body.to),
      });
      if (error || !data) return json(500, { ok: false, code: "server_error" });
      return json(200, data);
    }

    if (action === "book") {
      const host = typeof body.host === "string" ? body.host : "";
      const ipHash = typeof body.ip_hash === "string" ? body.ip_hash : "";
      const p = body.payload;
      if (!HOST.test(host) || !IP_HASH.test(ipHash) || !p || typeof p !== "object" || Array.isArray(p)) {
        return json(200, { ok: false, code: "invalid" });
      }
      const payload: Record<string, string> = {};
      for (const [k, max] of Object.entries(BOOK_LIMITS)) {
        const v = (p as Record<string, unknown>)[k];
        if (v === undefined || v === null) continue;
        if (typeof v !== "string" || v.length > max) return json(200, { ok: false, code: "invalid" });
        payload[k] = v;
      }
      const ua = typeof body.ua === "string" ? body.ua.slice(0, 200) : null;
      const { data, error } = await admin.rpc("site_book", { p_host: host, p_payload: payload, p_ip_hash: ipHash, p_ua: ua });
      if (error || !data || typeof data !== "object") return json(500, { ok: false, code: "server_error" });
      const answer = data as { ok?: boolean; code?: string };
      return json(answer.code === "limited" ? 429 : 200, answer);
    }

    // Infra round: a custom domain → the site it serves (only once Cloudflare verified it; null otherwise).
    if (action === "domain") {
      const host = typeof body.host === "string" ? body.host.toLowerCase() : "";
      if (!HOST.test(host)) return json(200, { site: null });
      const { data, error } = await admin.rpc("site_domain_resolve", { p_host: host });
      if (error) return json(500, { code: "server_error" });
      return json(200, { site: data ?? null });
    }

    // Infra round: the clinic purge (R2 / KV after a clinic or a domain is deleted; migration 20270580010000).
    if (action === "purge_pending") {
      const { data, error } = await admin.rpc("r2_cleanup_pending", { p_limit: 10 });
      if (error) return json(500, { code: "server_error" });
      return json(200, { clinics: Array.isArray(data) ? data : [] });
    }
    if (action === "purge_plan") {
      if (!optUuid(body.clinic_id)) return json(400, { code: "invalid" });
      const { data, error } = await admin.rpc("r2_cleanup_plan", { p_clinic: body.clinic_id });
      if (error) return json(500, { code: "server_error" });
      return json(200, { plan: data ?? null });
    }
    if (action === "purge_done") {
      if (!optUuid(body.clinic_id)) return json(400, { code: "invalid" });
      const result = body.result && typeof body.result === "object" && !Array.isArray(body.result) ? body.result : null;
      const err = typeof body.error === "string" ? body.error.slice(0, 300) : null;
      const { error } = await admin.rpc("r2_cleanup_done", { p_clinic: body.clinic_id, p_result: result, p_error: err });
      if (error) return json(500, { code: "server_error" });
      return json(200, { ok: true });
    }
    if (action === "worker_token") {
      const token = typeof body.token === "string" ? body.token : "";
      if (!/^[0-9a-f]{64}$/.test(token)) return json(200, { ok: false });
      const { data, error } = await admin.rpc("platform_worker_token_ok", { p_token: token });
      if (error) return json(500, { code: "server_error" });
      return json(200, { ok: data === true });
    }
    if (action === "known") {
      const orgs = Array.isArray(body.orgs) ? body.orgs.filter((x): x is string => !!optUuid(x)).slice(0, 1000) : [];
      const labels = Array.isArray(body.labels)
        ? body.labels.filter((x): x is string => typeof x === "string" && /^[a-z0-9-]{1,63}$/.test(x)).slice(0, 1000)
        : [];
      const { data, error } = await admin.rpc("r2_known", { p_orgs: orgs, p_labels: labels });
      if (error) return json(500, { code: "server_error" });
      return json(200, data ?? {});
    }

    if (action === "stats") {
      const rows = Array.isArray(body.rows) ? body.rows.slice(0, 500) : null;
      if (!rows) return json(400, { code: "invalid" });
      const clean = rows
        .filter((r): r is Record<string, unknown> => !!r && typeof r === "object" && !Array.isArray(r))
        .map((r) => ({
          host: typeof r.host === "string" ? r.host.slice(0, 120) : "",
          page: typeof r.page === "string" ? r.page.slice(0, 40) : "",
          day: typeof r.day === "string" ? r.day.slice(0, 10) : "",
          visits: Number.isInteger(r.visits) ? r.visits : 0,
          form_opens: Number.isInteger(r.form_opens) ? r.form_opens : 0,
          wa_clicks: Number.isInteger(r.wa_clicks) ? r.wa_clicks : 0,
          call_clicks: Number.isInteger(r.call_clicks) ? r.call_clicks : 0,
        }));
      const { data, error } = await admin.rpc("site_stats_add", { p_rows: clean });
      if (error) return json(500, { code: "server_error" });
      return json(200, { rows: data ?? 0 });
    }

    return notFound();
  } catch {
    return json(500, { code: "server_error" });
  }
});
