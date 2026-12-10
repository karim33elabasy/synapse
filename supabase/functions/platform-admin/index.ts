// platform-admin: the admin console's actions that need the Auth admin key. It verifies the
// caller's token and that they are a platform admin, then acts with the service role. Every action
// is written to platform_audit. Errors are returned as { "code": "<code>" } only.
// Actions: create_clinic, reset_password, set_member_active, delete_clinic; and for the growth engine
// (specs/016 US7): list_team, set_system_admin, set_passcode, connect_whatsapp, disconnect_whatsapp,
// whatsapp_status, get_app_config, set_app_config. WhatsApp keys go straight to Vault and are never logged.
// Growth engine platform (specs/017 US7, migration 20261220100600_engine_platform): preset_list, preset_get,
// preset_save, preset_apply (also for a clinic's hidden "Synapse team" member, for the app's Presets tab),
// preset_archive, price_list, price_set, ai_get, ai_set, ai_set_key, ai_usage, engine_status, spend_list,
// spend_set_cap; these run as the caller (the database checks who may) and write their own platform_audit rows.
// spend_reconcile is called by growth_nightly with the engine secret (x-engine-secret) and no user token.
// Growth reports (specs/019 M5, research R18): wa_health, also with the engine secret: the daily reading of every
// connected WhatsApp number through _shared/wa_health.ts, saved by wa_health_save. Both live in _shared/wa_nightly.ts
// since specs/023 and run each night inside meta-ads `nightly` (growth_nightly's one call); these actions stay.
// AI call log (owner's decision 2026-11-25, specs/017 decision 13, migration 20270110100000_ai_log): ai_calls_list,
// ai_call_get, ai_review_set, ai_agreement; they run as the caller and the database checks the platform admin.
// Growth reports console (specs/019 US8, M10 20270105100900_growth_console): growth_status (list, or one clinic with
// org_id), growth_set (start date with a reason, week start, thresholds), growth_prepare (the clinic's daily work
// now); they run as the caller and the database checks the platform admin and writes platform_audit.
// Clinic websites console (specs/024 US11, T034): sites_list, site_set (take down / restore with a reason, reopen or
// close the form, the monthly cap, a new subdomain), site_reserved; they run as the caller (platform_sites,
// platform_site_set, platform_site_reserved check the platform admin and write site_audit and platform_audit).
// Templates from the team (specs/024 US11, T049): templates_list, template_save (the pages pass the renderer's own
// validateSite, bundled by sites/build_schema.mjs into an R2 file that load.ts fetches and checks by SHA-256 (503
// schema_unavailable if it cannot; no other action needs it), before SQL checks them again), template_active
// (retire / restore), template_from_site (a clinic page stripped of clinic data, images and phone numbers, to review
// and save); they run as the caller (platform_templates, platform_template_save, platform_template_active,
// platform_template_from_site check the platform admin and write platform_audit).
// Support and contact (migration 20270511010000_support_settings): support_get, support_set {support}; they run as
// the caller (platform_support_get, platform_support_set check the platform admin, validate and write platform_audit).
// R2 cleanup and custom domains (infra round, migration 20270580010000): delete_clinic also empties the clinic's R2
// prefixes / KV keys through the Worker (`/_internal/purge`, a 5-minute token in platform_worker_tokens) and deletes its custom
// hostnames at Cloudflare (CLOUDFLARE_API_TOKEN); what cannot go at once stays in platform_r2_cleanups (written by
// triggers in the deleting transaction) for the Worker's hourly retry. r2_cleanups (list), r2_cleanup_retry {clinic_id},
// r2_orphans (R2 prefixes with no clinic / site), r2_orphan_clean {kind: clinic|label, id}, domains_list,
// domain_remove {id}.
// Website chat (migration 20270590010000_site_chat): chat_list {filter: all|leads, before?, limit?}, chat_get {session_id},
// chat_close {session_id}, chat_settings_get, chat_settings_set {settings}.
// Versions and connectivity (migrations 20270512010000_app_version_gate, 20270512010100_app_version_gate_store):
// versions_get, versions_set {versions}, versions_releases (the public GitHub releases); they run as the caller (platform_app_versions_get / _set check the platform
// admin, validate and write platform_audit). versions_get also says whether the Play Integrity secret exists (never
// its value).
import { createClient } from "npm:@supabase/supabase-js@2";
import { type NightDb, spendReconcile, waHealth } from "../_shared/wa_nightly.ts";
import bcrypt from "npm:bcryptjs@2.4.3";
import { withCors } from "../_shared/cors.ts";
import { schema } from "./load.ts";
import { cfConfig, deleteHostname, turnstileDomains } from "../_shared/cf_saas.ts";
import { type AiCtl, aiControl, type FileRow } from "./ai_control.ts";
import { BO_MODELS, callGemini } from "../_shared/bo.ts";
import { fetchPage } from "../_shared/doc_text.ts";

// Internal address for sign-in names; the same as staff-admin and the app.
const STAFF_EMAIL_DOMAIN = "staff.synapse.invalid";
const SIGN_IN_NAME = /^[a-z][a-z0-9.-]{2,31}$/;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
// Actions a clinic's hidden Synapse team member may call too (the database checks the clinic).
const TEAM_ACTIONS = new Set(["preset_list", "preset_get", "preset_save", "preset_apply"]);

// CORS (../_shared/cors.ts withCors): the console (https://bondxtech.com/admincontrol, localhost, or a file:// copy) and the web app.

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });
const fail = (status: number, code: string) => json(status, { code });

type Admin = ReturnType<typeof createClient>;

Deno.serve(withCors(async (req: Request) => {
  try {
    if (req.method !== "POST") return fail(405, "method_not_allowed");
    const url = Deno.env.get("SUPABASE_URL")!;
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

    let body: Record<string, unknown>;
    try {
      body = await req.json();
    } catch {
      return fail(400, "invalid_input");
    }
    const admin = createClient(url, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    // The nightly job: no user, the engine secret instead; only spend_reconcile and wa_health.
    const engineSecret = req.headers.get("x-engine-secret");
    if (engineSecret !== null) {
      const { data: ok } = await admin.rpc("engine_secret_ok", { p_secret: engineSecret });
      if (ok !== true) return fail(403, "not_allowed");
      // The same steps run each night inside meta-ads `nightly` (specs/023); these stay for the console and by hand.
      const night = { budgetMs: 100_000, graphVersion: Deno.env.get("GRAPH_VERSION") ?? undefined };
      if (body.action === "spend_reconcile") return json(200, await spendReconcile(admin as unknown as NightDb, night));
      if (body.action === "wa_health") return json(200, await waHealth(admin as unknown as NightDb, night));
      return fail(403, "not_allowed");
    }

    const caller = createClient(url, anonKey, {
      global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: userData, error: userError } = await caller.auth.getUser();
    if (userError || !userData.user) return fail(401, "not_allowed");
    const { data: isAdmin } = await caller.rpc("is_platform_admin");
    if (isAdmin !== true) {
      // A clinic's hidden Synapse team member reaches the presets of that clinic only.
      const orgId = typeof body.org_id === "string" && UUID.test(body.org_id) ? body.org_id : null;
      if (!TEAM_ACTIONS.has(String(body.action)) || orgId === null) return fail(403, "not_allowed");
      const { data: actor } = await caller.rpc("platform_actor", { p_org: orgId });
      if (typeof actor !== "string") return fail(403, "not_allowed");
    }
    const adminId = userData.user.id;
    // The chat tables have no generated types; typed loosely on purpose (service role, platform admin verified above).
    // deno-lint-ignore no-explicit-any
    const cdb = admin as any;

    // AI control panels (website assistant, clinics' agent): ai_control.ts.
    {
      const r = await aiControl(String(body.action), body, aiCtl(admin, cdb, adminId, req));
      if (r) return r;
    }

    switch (body.action) {
      case "create_clinic":
        return await createClinic(admin, adminId, body);
      case "reset_password":
        return await resetPassword(admin, adminId, body);
      case "set_member_active":
        return await setMemberActive(admin, adminId, body);
      case "delete_clinic":
        return await deleteClinic(caller, admin, adminId, body);
      case "r2_cleanups":
        return await rpc(caller, "platform_r2_cleanups_list", {}, "cleanups");
      case "r2_cleanup_retry": {
        if (!isUuid(body.clinic_id)) return fail(400, "invalid_input");
        await admin.from("platform_r2_cleanups").update({ attempts: 0, last_try_at: null, done_at: null }).eq("clinic_id", body.clinic_id);
        const r = await cleanupClinic(admin, body.clinic_id as string);
        await log(admin, adminId, "r2_cleanup_retry", null, { clinic_id: body.clinic_id, ...r });
        return json(200, r);
      }
      case "r2_orphans": {
        const r = await workerCall(admin, "/_internal/orphans", {});
        return r ? json(200, { orphans: r }) : fail(502, "worker_unavailable");
      }
      case "r2_orphan_clean": {
        // An orphan prefix becomes a cleanup row; the Worker's plan still refuses anything a clinic or site uses.
        const kind = body.kind, id = typeof body.id === "string" ? body.id.toLowerCase() : "";
        let clinicId: string;
        if (kind === "clinic" && UUID.test(id)) {
          clinicId = id;
          await admin.from("platform_r2_cleanups").upsert({ clinic_id: id, clinic_name: "(orphan)", done_at: null, attempts: 0, last_try_at: null }, { onConflict: "clinic_id" });
        } else if (kind === "label" && /^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$/.test(id)) {
          clinicId = crypto.randomUUID();
          await admin.from("platform_r2_cleanups").insert({ clinic_id: clinicId, clinic_name: `(orphan ${id})`, labels: [id] });
        } else return fail(400, "invalid_input");
        const r = await cleanupClinic(admin, clinicId);
        await log(admin, adminId, "r2_orphan_clean", null, { kind, id, ...r });
        return json(200, r);
      }
      case "domains_list":
        return await rpc(caller, "platform_site_domains", {}, "domains");
      case "domain_remove":
        return await domainRemove(admin, adminId, body);
      case "list_team":
        return await listTeam(admin);
      case "set_system_admin":
        return await setSystemAdmin(caller, admin, adminId, body);
      case "set_passcode":
        return await setPasscode(admin, adminId, body);
      case "connect_whatsapp":
        return await connectWhatsapp(admin, adminId, body);
      case "disconnect_whatsapp":
        return await disconnectWhatsapp(admin, adminId, body);
      case "whatsapp_status":
        return await whatsappStatus(admin, body);
      case "get_app_config":
        return await getAppConfig(admin);
      case "set_app_config":
        return await setAppConfig(admin, adminId, body);
      case "preset_list":
        return await rpc(caller, "platform_preset_list", {
          p_org: uuidOrNull(body.org_id),
          p_archived: body.archived === true,
        }, "presets");
      case "preset_get":
        if (!isUuid(body.preset_id)) return fail(400, "invalid_input");
        return await rpc(caller, "platform_preset_get", { p_preset: body.preset_id, p_org: uuidOrNull(body.org_id) },
          "preset");
      case "preset_save":
        if (!isUuid(body.org_id) || !isUuid(body.flow_id)) return fail(400, "invalid_input");
        return await rpc(caller, "preset_save", {
          p_org: body.org_id,
          p_flow: body.flow_id,
          p_key: text(body.key, 61),
          p_name_en: text(body.name_en, 120),
          p_name_ar: text(body.name_ar, 120),
          p_description_en: text(body.description_en, 1000),
          p_description_ar: text(body.description_ar, 1000),
          p_department_hint: text(body.department_hint, 200),
          p_country_hint: text(body.country_hint, 2),
        }, "preset");
      case "preset_apply":
        if (!isUuid(body.org_id) || !isUuid(body.preset_id)) return fail(400, "invalid_input");
        return await rpc(caller, "preset_apply", {
          p_org: body.org_id,
          p_preset: body.preset_id,
          p_dialect: text(body.dialect, 10),
        }, "applied");
      case "preset_archive":
        if (!isUuid(body.preset_id)) return fail(400, "invalid_input");
        return await rpc(caller, "platform_preset_archive", { p_preset: body.preset_id, p_archived: body.archived !== false },
          "ok");
      case "price_list":
        return await rpc(caller, "platform_price_list", {}, "prices");
      case "price_set":
        return await rpc(caller, "platform_price_set", {
          p_country: text(body.country, 2) ?? "",
          p_category: text(body.category, 20) ?? "",
          p_usd_micro: typeof body.usd_micro === "number" ? Math.round(body.usd_micro) : null,
          p_valid_from: text(body.valid_from, 10),
          p_note: text(body.note, 300),
        }, "id");
      case "ai_get":
        return await rpc(caller, "platform_ai_get", {}, "settings");
      case "ai_set":
        return await rpc(caller, "platform_ai_set", {
          p_settings: body.settings && typeof body.settings === "object" ? body.settings : {},
        }, "ok");
      case "ai_set_key":
        // The key goes straight to Vault; it is never logged or returned.
        return await rpc(caller, "platform_ai_set_key", { p_key: typeof body.key === "string" ? body.key : "" }, "ok");
      case "ai_usage":
        return await rpc(caller, "platform_ai_usage", { p_days: typeof body.days === "number" ? body.days : 14 }, "usage");
      case "ai_calls_list":
        return await rpc(caller, "ai_calls_list", {
          p_org: isUuid(body.org_id) ? body.org_id : null,
          p_outcome: text(body.outcome, 20),
          p_from: text(body.from, 10),
          p_to: text(body.to, 10),
          p_reviewed: typeof body.reviewed === "boolean" ? body.reviewed : null,
          p_purpose: text(body.purpose, 40),
          p_model: text(body.model, 80),
          p_before: text(body.before, 40),
          p_limit: typeof body.limit === "number" ? Math.round(body.limit) : 50,
        }, "calls");
      case "ai_call_get":
        if (!isUuid(body.id)) return fail(400, "invalid_input");
        return await rpc(caller, "ai_call_get", { p_id: body.id }, "call");
      case "ai_review_set":
        if (!isUuid(body.call_id) || !isUuid(body.conversation_id)) return fail(400, "invalid_input");
        return await rpc(caller, "ai_review_set", {
          p_call: body.call_id,
          p_conversation: body.conversation_id,
          p_grade: text(body.grade, 10),
          p_service: text(body.service, 40),
          p_note: text(body.note, 500),
        }, "review");
      case "ai_agreement":
        return await rpc(caller, "ai_agreement", {
          p_from: text(body.from, 10),
          p_to: text(body.to, 10),
          p_org: isUuid(body.org_id) ? body.org_id : null,
        }, "agreement");
      case "engine_status":
        return await rpc(caller, "platform_engine_status", {}, "status");
      // specs/019 US8: the Growth card and clinic › Growth tab (M10). Each function checks the platform admin itself.
      case "growth_status":
        if (body.org_id !== undefined && body.org_id !== null && !isUuid(body.org_id)) return fail(400, "invalid_input");
        return isUuid(body.org_id)
          ? await rpc(caller, "platform_growth_clinic", { p_org: body.org_id }, "growth")
          : await rpc(caller, "platform_growth_list", {}, "clinics");
      case "growth_set":
        if (!isUuid(body.org_id) || !body.changes || typeof body.changes !== "object") return fail(400, "invalid_input");
        return await rpc(caller, "platform_growth_set", { p_org: body.org_id, p_changes: body.changes }, "result");
      case "growth_prepare":
        if (!isUuid(body.org_id)) return fail(400, "invalid_input");
        return await rpc(caller, "platform_growth_prepare", { p_org: body.org_id }, "result");
      case "spend_list":
        return await rpc(caller, "platform_spend_list", {}, "clinics");
      case "spend_set_cap":
        if (!isUuid(body.org_id) || typeof body.usd !== "number") return fail(400, "invalid_input");
        return await rpc(caller, "spend_set_cap", { p_org: body.org_id, p_usd: body.usd, p_reason: text(body.reason, 200) },
          "cap_usd_micro");
      // Support and contact details shown in every clinic's app (migration 20270511010000_support_settings).
      // platform_support_get / platform_support_set check the platform admin, validate every field and write
      // platform_audit themselves.
      case "versions_get": {
        const { data, error } = await caller.rpc("platform_app_versions_get", {});
        if (error) return await rpc(caller, "platform_app_versions_get", {}, "versions");
        const secret = (Deno.env.get("PLAY_INTEGRITY_SERVICE_ACCOUNT") ?? "").trim() !== "";
        return json(200, { versions: data, play_integrity_secret: secret });
      }
      case "versions_releases": {
        // The app's public GitHub releases (the console's CSP lets it reach only Supabase, so the list comes from
        // here). Tags and dates only.
        const res = await fetch("https://api.github.com/repos/karim33elabasy/synapse/releases?per_page=10", {
          headers: { accept: "application/vnd.github+json", "user-agent": "synapse-platform-admin" },
        });
        if (!res.ok) return fail(502, "server_error");
        const list = (await res.json()) as Array<Record<string, unknown>>;
        return json(200, {
          releases: list.filter((r) => r.draft !== true).map((r) => ({
            tag: String(r.tag_name ?? ""),
            published_at: r.published_at ?? r.created_at ?? null,
            prerelease: r.prerelease === true,
          })),
        });
      }
      case "versions_set":
        if (!body.versions || typeof body.versions !== "object" || Array.isArray(body.versions)) {
          return fail(400, "invalid_input");
        }
        return await rpc(caller, "platform_app_versions_set", { p_value: body.versions }, "versions");
      case "support_get":
        return await rpc(caller, "platform_support_get", {}, "support");
      case "support_set":
        if (!body.support || typeof body.support !== "object" || Array.isArray(body.support)) {
          return fail(400, "invalid_input");
        }
        return await rpc(caller, "platform_support_set", { p_value: body.support }, "support");
      // specs/024 US11: the console's Sites tab. Each function checks the platform admin and writes site_audit and
      // platform_audit itself.
      case "sites_list":
        return await rpc(caller, "platform_sites", {}, "sites");
      case "site_set": {
        if (!isUuid(body.site_id) || !body.patch || typeof body.patch !== "object" || Array.isArray(body.patch)) {
          return fail(400, "invalid_input");
        }
        const p = body.patch as Record<string, unknown>;
        const patch: Record<string, unknown> = {};
        // A value that is not text reaches SQL as "?" so it is refused there (invalid_value), never stored as null.
        const word = (v: unknown, max: number) => text(v, max) ?? "?";
        if (p.form_state !== undefined) patch.form_state = word(p.form_state, 20);
        if (p.submission_cap !== undefined) {
          patch.submission_cap = p.submission_cap === null ? null
            : typeof p.submission_cap === "number" ? Math.round(p.submission_cap) : "?";
        }
        if (p.state !== undefined) patch.state = word(p.state, 20);
        if (p.subdomain !== undefined) patch.subdomain = word(p.subdomain, 40);
        if (p.reason !== undefined) patch.reason = text(p.reason, 300);
        // specs/025: the builder's platform switches. A value of the wrong kind reaches SQL as "?" (invalid_value).
        if (p.custom_code !== undefined) patch.custom_code = word(p.custom_code, 3);
        if (p.credit_footer !== undefined) patch.credit_footer = word(p.credit_footer, 5);
        if (p.palette_locked !== undefined) patch.palette_locked = typeof p.palette_locked === "boolean" ? p.palette_locked : "?";
        if (p.colors !== undefined) {
          const PALETTE = ["primary", "accent", "text", "muted", "bg", "surface", "soft", "success", "danger"];
          const c = p.colors;
          const ok = c !== null && typeof c === "object" && !Array.isArray(c) &&
            Object.entries(c as Record<string, unknown>).every(([k, v]) =>
              PALETTE.includes(k) && typeof v === "string" && /^#[0-9a-fA-F]{6}$/.test(v));
          patch.colors = ok ? c : "?";
        }
        return await rpc(caller, "platform_site_set", { p_site: body.site_id, p_patch: patch }, "result");
      }
      // specs/025: a clinic's storage limit (platform_org_set checks the platform admin, needs a reason, audits).
      case "org_set": {
        if (!isUuid(body.org_id)) return fail(400, "invalid_input");
        const l = body.storage_limit_bytes;
        // null resets to the platform default; anything else that is not a whole number reaches SQL as "?" (invalid_value).
        const limit = l === null ? null : typeof l === "number" && Number.isInteger(l) && l >= 0 ? l : "?";
        return await rpc(caller, "platform_org_set",
          { p_org: body.org_id, p_patch: { storage_limit_bytes: limit, reason: text(body.reason, 300) } }, "storage");
      }
      case "site_reserved":
        if (typeof body.on !== "boolean") return fail(400, "invalid_input");
        return await rpc(caller, "platform_site_reserved", { p_name: text(body.name, 40) ?? "", p_on: body.on }, "ok");
      // specs/024 US11 (T049): templates from the team.
      case "templates_list":
        return await rpc(caller, "platform_templates", {}, "templates");
      case "template_save": {
        const key = text(body.key, 40);
        const row = body.row;
        if (!key || !/^[a-z0-9_]{2,40}$/.test(key) || !row || typeof row !== "object" || Array.isArray(row)) {
          return fail(400, "invalid_input");
        }
        const r = row as Record<string, unknown>;
        const theme = r.theme && typeof r.theme === "object" && !Array.isArray(r.theme) ? r.theme : undefined;
        // specs/025: a template may hold custom code only when the platform admin allows it explicitly on this save.
        // The schema bundle lives in R2 (load.ts): fetched only here, checked by SHA-256; unavailable -> 503, nothing saved.
        const S = await schema().catch(() => null);
        if (!S) return fail(503, "schema_unavailable");
        const { DEFAULT_LANGUAGES, errorDetail, validateSite } = S;
        const check = validateSite({ subdomain: "template-check", default_lang: "ar", extra_langs: ["en"], theme }, r.pages,
          DEFAULT_LANGUAGES, { customCode: body.allow_custom_code === true });
        if (!check.ok) {
          return json(422, { code: "invalid_site", errors: check.errors.slice(0, 50), detail: errorDetail(check.errors) });
        }
        return await rpc(caller, "platform_template_save", { p_key: key, p_row: r }, "template");
      }
      case "template_active":
        if (typeof body.on !== "boolean") return fail(400, "invalid_input");
        return await rpc(caller, "platform_template_active", { p_key: text(body.key, 40) ?? "", p_on: body.on }, "template");
      case "template_from_site":
        if (!isUuid(body.site_id)) return fail(400, "invalid_input");
        return await rpc(caller, "platform_template_from_site",
          { p_site: body.site_id, p_slug: typeof body.slug === "string" ? body.slug.slice(0, 40) : "" }, "page");
      // Website visitor chat ("Bo", migration 20270590010000_site_chat): the caller is already a verified platform admin;
      // the tables are service-role only. Settings changes and closing a chat are written to platform_audit.
      case "chat_list": {
        const before = typeof body.before === "string" && !Number.isNaN(Date.parse(body.before)) ? body.before : null;
        const { data, error } = await cdb.rpc("site_chat_admin_list", {
          p_leads_only: body.filter === "leads", p_before: before,
          p_limit: typeof body.limit === "number" ? Math.max(1, Math.min(100, Math.round(body.limit))) : 25,
        });
        if (error) return fail(500, "server_error");
        const day = new Date(); day.setUTCHours(0, 0, 0, 0);
        const week = new Date(Date.now() - 7 * 86_400_000);
        const [today, leads] = await Promise.all([
          cdb.from("site_chat_sessions").select("id", { count: "exact", head: true }).gte("started_at", day.toISOString()),
          cdb.from("site_chat_sessions").select("id", { count: "exact", head: true }).gte("lead_captured_at", week.toISOString()),
        ]);
        return json(200, { sessions: data ?? [], counters: { today: today.count ?? 0, leads_week: leads.count ?? 0 } });
      }
      case "chat_get": {
        if (!isUuid(body.session_id)) return fail(400, "invalid_input");
        const { data: sess } = await cdb.from("site_chat_sessions").select("*").eq("id", body.session_id).maybeSingle();
        if (!sess) return fail(404, "not_found");
        const { data: msgs } = await cdb.from("site_chat_messages").select("id, role, content, created_at")
          .eq("session_id", body.session_id).order("created_at", { ascending: true }).limit(500);
        const { ip_hash: _omit, ...safe } = sess as Record<string, unknown>;
        return json(200, { session: safe, messages: msgs ?? [] });
      }
      case "chat_close": {
        if (!isUuid(body.session_id)) return fail(400, "invalid_input");
        const { data, error } = await cdb.from("site_chat_sessions").update({ status: "closed" }).eq("id", body.session_id).select("id").maybeSingle();
        if (error) return fail(500, "server_error");
        if (!data) return fail(404, "not_found");
        await log(cdb, adminId, "chat_close", null, { session_id: body.session_id });
        return json(200, { ok: true });
      }
      case "chat_settings_get": {
        const { data, error } = await cdb.from("site_chat_settings")
          .select("enabled, system_knowledge, daily_message_cap, per_session_cap, notify_email, updated_at").eq("id", 1).maybeSingle();
        if (error) return fail(500, "server_error");
        return json(200, { settings: data });
      }
      case "chat_settings_set": {
        const s = body.settings;
        if (!s || typeof s !== "object" || Array.isArray(s)) return fail(400, "invalid_input");
        const v = s as Record<string, unknown>;
        const int = (x: unknown, max: number) => typeof x === "number" && Number.isInteger(x) && x >= 0 && x <= max;
        const email = typeof v.notify_email === "string" ? v.notify_email.trim() : "";
        if (typeof v.enabled !== "boolean" || typeof v.system_knowledge !== "string" || v.system_knowledge.length > 20000 ||
          !int(v.daily_message_cap, 100000) || !int(v.per_session_cap, 1000) ||
          (email !== "" && (email.length > 200 || !/^[^\s@<>]+@[^\s@<>]+\.[^\s@<>]{2,}$/.test(email)))) {
          return fail(400, "invalid_input");
        }
        const { error } = await cdb.from("site_chat_settings").update({
          enabled: v.enabled, system_knowledge: v.system_knowledge, daily_message_cap: v.daily_message_cap,
          per_session_cap: v.per_session_cap, notify_email: email || null, updated_at: new Date().toISOString(),
        }).eq("id", 1);
        if (error) return fail(500, "server_error");
        await log(cdb, adminId, "chat_settings_set", null, {
          enabled: v.enabled, daily_message_cap: v.daily_message_cap, per_session_cap: v.per_session_cap,
          knowledge_chars: (v.system_knowledge as string).length,
        });
        return json(200, { ok: true });
      }
      default:
        return fail(400, "invalid_input");
    }
  } catch (_) {
    return fail(500, "server_error");
  }
}, { allowNull: true }));

// ---- AI control wiring (the real database, model, R2 and web fetch behind ai_control.ts's AiCtl) ----

const FILE_COLS = "id, name, kind, mime, bytes, r2_key, source_url, chars, enabled, status, error, created_at, updated_at";
// deno-lint-ignore no-explicit-any
function aiCtl(admin: Admin, cdb: any, adminId: string, req: Request): AiCtl {
  const modelOk = (m: unknown) => typeof m === "string" && BO_MODELS.some((x) => x.id === m);
  return {
    adminId,
    audit: async (action, detail) => {
      await log(admin, adminId, action, null, detail).catch(() => null);
    },
    db: {
      rpc: async (fn, args) => {
        const { data, error } = await cdb.rpc(fn, args);
        return { data, error: error ? { message: String(error.message ?? "") } : null };
      },
      boSettings: async () => {
        const { data } = await cdb.from("site_chat_settings").select("*").eq("id", 1).maybeSingle();
        return data ?? null;
      },
      aiSettingsModel: async () => {
        const { data } = await cdb.from("ai_settings").select("model").eq("id", 1).maybeSingle();
        const m = String(data?.model ?? "");
        return modelOk(m) ? m : (m || "gemini-3.1-flash-lite");
      },
      listFiles: async (withContent) => {
        const { data } = await cdb.from("site_chat_files").select(withContent ? `${FILE_COLS}, content` : FILE_COLS)
          .order("created_at", { ascending: true }).limit(100);
        return (data ?? []) as FileRow[];
      },
      getFile: async (id) => {
        const { data } = await cdb.from("site_chat_files").select(FILE_COLS).eq("id", id).maybeSingle();
        return (data as FileRow | null) ?? null;
      },
      insertFile: async (row) => {
        const { data, error } = await cdb.from("site_chat_files").insert(row).select(FILE_COLS).single();
        if (error) throw error;
        return data as FileRow;
      },
      updateFile: async (id, patch) => {
        const { data } = await cdb.from("site_chat_files").update(patch).eq("id", id).select("id").maybeSingle();
        return !!data;
      },
      deleteFile: async (id) => {
        const { error } = await cdb.from("site_chat_files").delete().eq("id", id);
        return !error;
      },
      agentPlatform: async () => {
        const [{ data: p }, { data: c }] = await Promise.all([
          cdb.from("ai_agent_platform").select("guidance, temperature, max_tokens, defaults, version, updated_at").eq("id", 1).maybeSingle(),
          cdb.from("platform_settings").select("value").eq("key", "ai_agent").maybeSingle(),
        ]);
        if (!p) return null;
        const v = (c?.value ?? {}) as Record<string, unknown>;
        return { ...p, enabled: v.enabled !== false, models: v.models ?? {}, quota: v.quota ?? {}, test_daily: v.test_daily ?? null };
      },
      emails: async (ids) => {
        const out: Record<string, string> = {};
        for (const id of ids.slice(0, 20)) {
          const { data } = await admin.auth.admin.getUserById(id);
          if (data?.user?.email) out[id] = data.user.email;
        }
        return out;
      },
      versions: async (scope) => {
        const { data } = await cdb.from("platform_ai_versions").select("version, note, changed_by, changed_at").eq("scope", scope)
          .order("version", { ascending: false }).limit(50);
        return data ?? [];
      },
      version: async (scope, version) => {
        const { data } = await cdb.from("platform_ai_versions").select("snapshot").eq("scope", scope).eq("version", version).maybeSingle();
        return data?.snapshot ?? null;
      },
    },
    aiKey: async () => {
      const { data } = await cdb.rpc("ai_key");
      return typeof data === "string" && data.length >= 20 ? data : null;
    },
    model: callGemini,
    // A PDF is read by the model, as the clinics' knowledge base does (the model reads the file's text; nothing is stored there).
    pdfText: async (key, base64) => {
      const { data: s } = await cdb.from("ai_settings").select("model").eq("id", 1).maybeSingle();
      const model = String(s?.model ?? "gemini-3.1-flash-lite");
      const res = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, {
        method: "POST", headers: { "content-type": "application/json", "x-goog-api-key": key }, signal: AbortSignal.timeout(50_000),
        body: JSON.stringify({ contents: [{ role: "user", parts: [{ inlineData: { mimeType: "application/pdf", data: base64 } },
          { text: "Return the full text of this document as plain text, keeping headings and lists. No commentary." }] }],
          generationConfig: { temperature: 0, maxOutputTokens: 16000 } }),
      });
      if (!res.ok) throw new Error(`model_http_${res.status}`);
      const j = await res.json() as { candidates?: { content?: { parts?: { text?: string; thought?: boolean }[] } }[] };
      return (j.candidates?.[0]?.content?.parts ?? []).filter((x) => !x.thought).map((x) => x.text ?? "").join("");
    },
    r2: {
      put: async (key, bytes, mime) => {
        const t = await tokenFor(admin);
        if (!t) return false;
        try {
          const r = await fetch(`https://static.${Deno.env.get("SITES_ROOT_DOMAIN") ?? "bondxtech.com"}/_internal/kb/put?key=${encodeURIComponent(key)}`, {
            method: "POST", headers: { authorization: `Bearer ${t}`, "x-content-type": mime, "content-type": "application/octet-stream" },
            body: bytes as Uint8Array<ArrayBuffer>, signal: AbortSignal.timeout(30_000),
          });
          return r.ok;
        } catch {
          return false;
        }
      },
      del: async (key) => {
        const r = await workerCall(admin, `/_internal/kb/delete?key=${encodeURIComponent(key)}`, {});
        return r !== null;
      },
    },
    page: fetchPage,
    // The clinics' agent test runs inside ai-agent (same prompt, tools as dry runs, nothing sent to Meta).
    agentTest: async (b) => {
      const r = await fetch(`${Deno.env.get("SUPABASE_URL")}/functions/v1/ai-agent`, {
        method: "POST", signal: AbortSignal.timeout(60_000),
        headers: { "content-type": "application/json", authorization: req.headers.get("Authorization") ?? "", apikey: Deno.env.get("SUPABASE_ANON_KEY") ?? "" },
        body: JSON.stringify(b),
      });
      return new Response(await r.text(), { status: r.status, headers: { "content-type": "application/json" } });
    },
  };
}

async function log(admin: Admin, adminId: string, action: string, orgId: string | null, detail: unknown) {
  await admin.from("platform_audit").insert({ admin_id: adminId, action, org_id: orgId, detail });
}

function passwordOk(password: string, signInName: string): boolean {
  return password.length >= 8 && password.length <= 72 && password !== signInName;
}

async function createClinic(admin: Admin, adminId: string, body: Record<string, unknown>) {
  const name = typeof body.name === "string" ? body.name.trim() : "";
  const branchName = typeof body.branch_name === "string" ? body.branch_name.trim() : "";
  const branchCode = typeof body.branch_code === "string" ? body.branch_code.trim().toUpperCase() : "";
  const displayName = typeof body.owner_name === "string" ? body.owner_name.trim() : "";
  const signInName = typeof body.owner_login === "string" ? body.owner_login.trim().toLowerCase() : "";
  const password = typeof body.owner_password === "string" ? body.owner_password : "";
  const country = typeof body.country === "string" ? body.country.trim().toUpperCase() : "";

  if (name.length < 2 || name.length > 80 || branchName.length < 2 || !/^[A-Z]{2,4}$/.test(branchCode) ||
      displayName.length < 2) {
    return fail(400, "invalid_input");
  }
  if (!SIGN_IN_NAME.test(signInName)) return fail(400, "sign_in_name_invalid");
  if (!passwordOk(password, signInName)) return fail(400, "password_invalid");

  const { data: taken } = await admin.from("members").select("id").eq("sign_in_name", signInName)
    .maybeSingle();
  if (taken) return fail(409, "sign_in_name_taken");

  const created = await admin.auth.admin.createUser({
    email: `${signInName}@${STAFF_EMAIL_DOMAIN}`,
    password,
    email_confirm: true,
  });
  if (created.error || !created.data.user) {
    const already = (created.error?.message ?? "").toLowerCase().includes("already");
    return already ? fail(409, "sign_in_name_taken") : fail(500, "server_error");
  }
  const userId = created.data.user.id;
  const { data: orgId, error } = await admin.rpc("create_clinic", {
    p_name: name,
    p_branches: [{ name: branchName, code: branchCode }],
    p_owner_user_id: userId,
    p_owner_display_name: displayName,
    p_owner_sign_in_name: signInName,
  });
  if (error || !orgId) {
    // Nothing is left half-made.
    await admin.auth.admin.deleteUser(userId);
    return fail(400, "invalid_input");
  }
  if (/^[A-Z]{2}$/.test(country)) {
    const { data: org } = await admin.from("organizations").select("settings").eq("id", orgId).single();
    await admin.from("organizations")
      .update({ settings: { ...(org?.settings ?? {}), country } })
      .eq("id", orgId);
  }
  // Every new clinic starts with a 30-day trial.
  const today = new Date();
  const end = new Date(today.getTime() + 30 * 86400000);
  await admin.from("subscriptions").insert({
    org_id: orgId,
    status: "trial",
    starts_on: today.toISOString().slice(0, 10),
    ends_on: end.toISOString().slice(0, 10),
    notes: "30-day trial",
    created_by: adminId,
  });
  await log(admin, adminId, "clinic_created", orgId as string, { name, owner_login: signInName, country });
  return json(200, { org_id: orgId });
}

async function member(admin: Admin, memberId: unknown) {
  if (typeof memberId !== "string" || !UUID.test(memberId)) return null;
  const { data } = await admin.from("members")
    .select("id, org_id, user_id, sign_in_name, display_name")
    .eq("id", memberId)
    .maybeSingle();
  return data as { id: string; org_id: string; user_id: string; sign_in_name: string; display_name: string } | null;
}

async function resetPassword(admin: Admin, adminId: string, body: Record<string, unknown>) {
  const m = await member(admin, body.member_id);
  if (!m) return fail(404, "member_not_found");
  const password = typeof body.password === "string" ? body.password : "";
  if (!passwordOk(password, m.sign_in_name)) return fail(400, "password_invalid");
  const r = await admin.auth.admin.updateUserById(m.user_id, { password });
  if (r.error) return fail(500, "server_error");
  // The member chooses their own password at the next sign-in.
  await admin.from("members").update({ must_change_password: true }).eq("id", m.id);
  await log(admin, adminId, "password_reset", m.org_id, { member: m.display_name });
  return json(200, { ok: true });
}

async function setMemberActive(admin: Admin, adminId: string, body: Record<string, unknown>) {
  const m = await member(admin, body.member_id);
  if (!m) return fail(404, "member_not_found");
  const active = body.active === true;
  const reason = typeof body.reason === "string" ? body.reason.trim() : "";
  if (!active && (reason.length < 1 || reason.length > 200)) return fail(400, "reason_required");
  const r = await admin.auth.admin.updateUserById(m.user_id, {
    ban_duration: active ? "none" : "876000h",
  });
  if (r.error) return fail(500, "server_error");
  await admin.from("members")
    .update({ is_active: active, disabled_reason: active ? null : reason })
    .eq("id", m.id);
  await log(admin, adminId, active ? "member_enabled" : "member_disabled", m.org_id, {
    member: m.display_name,
    reason: reason || null,
  });
  return json(200, { ok: true });
}

// Deletes a clinic: the database rows go in one transaction (admin_delete_clinic, called as the
// admin so it checks them and logs who did it), then its staff's Auth accounts and its stored
// files. If a cleanup step fails the clinic is still gone; what was left is logged.
async function deleteClinic(caller: Admin, admin: Admin, adminId: string, body: Record<string, unknown>) {
  const orgId = body.org_id;
  if (typeof orgId !== "string" || !UUID.test(orgId)) return fail(400, "invalid_input");
  const { data, error } = await caller.rpc("admin_delete_clinic", {
    p_org: orgId,
    p_confirm_name: typeof body.confirm_name === "string" ? body.confirm_name : "",
    p_reason: typeof body.reason === "string" ? body.reason : "",
  });
  if (error) {
    const code = /^[a-z_]+/.exec(error.message ?? "")?.[0];
    const known = ["not_found", "name_mismatch", "reason_required", "not_allowed", "delete_blocked"];
    return fail(code === "not_allowed" ? 403 : 400, known.includes(code ?? "") ? code! : "server_error");
  }
  const userIds: string[] = Array.isArray(data?.user_ids) ? data.user_ids : [];
  const failedUsers: string[] = [];
  for (const id of userIds) {
    const r = await admin.auth.admin.deleteUser(id);
    if (r.error && r.error.status !== 404) failedUsers.push(id);
  }
  let filesRemoved = 0;
  let filesFailed = false;
  const bucket = admin.storage.from("clinic-brand");
  const { data: files, error: listError } = await bucket.list(orgId, { limit: 1000 });
  if (listError) {
    filesFailed = true;
  } else if (files && files.length > 0) {
    const r = await bucket.remove(files.map((f) => `${orgId}/${f.name}`));
    if (r.error) filesFailed = true;
    else filesRemoved = files.length;
  }
  // R2 / KV / custom hostnames: the deleting transaction wrote the cleanup row; carry it out now.
  const r2 = await cleanupClinic(admin, orgId);
  if (failedUsers.length > 0 || filesFailed || !r2.complete) {
    await log(admin, adminId, "clinic_delete_cleanup_failed", null, {
      clinic_id: orgId,
      accounts_left: failedUsers,
      files_left: filesFailed,
      r2_left: !r2.complete,
      r2_error: r2.error ?? null,
    });
  }
  return json(200, {
    ok: true,
    removed: data?.removed ?? {},
    accounts_deleted: userIds.length - failedUsers.length,
    accounts_left: failedUsers.length,
    files_removed: filesRemoved,
    files_left: filesFailed,
    r2_deleted: r2.deleted,
    r2_pending: !r2.complete,
  });
}

// ---- R2 cleanup and custom domains (infra round) ----

/**
 * The Worker's internal routes (static host): purge / orphans. The caller proves itself with a fresh random token whose
 * SHA-256 sits in platform_worker_tokens for 5 minutes (the Worker asks the database through sites-public); no shared
 * secret lives here. Null when unreachable.
 */
let workerToken: { token: string; until: number } | null = null;
async function tokenFor(admin: Admin): Promise<string | null> {
  if (workerToken && workerToken.until > Date.now()) return workerToken.token;
  const token = Array.from(crypto.getRandomValues(new Uint8Array(32)), (x) => x.toString(16).padStart(2, "0")).join("");
  const sha = Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(token))), (x) => x.toString(16).padStart(2, "0")).join("");
  const now = Date.now();
  await admin.from("platform_worker_tokens").delete().lt("expires_at", new Date(now).toISOString());
  const { error } = await admin.from("platform_worker_tokens").insert({ sha256: sha, purpose: "purge", expires_at: new Date(now + 5 * 60_000).toISOString() });
  if (error) return null;
  workerToken = { token, until: now + 4 * 60_000 };
  return token;
}

async function workerCall(admin: Admin, path: string, body: Record<string, unknown>): Promise<Record<string, unknown> | null> {
  const secret = await tokenFor(admin);
  if (!secret) return null;
  try {
    const r = await fetch(`https://static.${Deno.env.get("SITES_ROOT_DOMAIN") ?? "bondxtech.com"}${path}`, {
      method: "POST",
      headers: { authorization: `Bearer ${secret}`, "content-type": "application/json" },
      body: JSON.stringify(body),
      signal: AbortSignal.timeout(25_000),
    });
    if (!r.ok) return null;
    return await r.json();
  } catch {
    return null;
  }
}

/**
 * One clinic's cleanup now: its custom hostnames at Cloudflare, then the Worker's purge (a few rounds; each round is
 * idempotent). What is left stays pending in platform_r2_cleanups for the hourly retry and the console.
 */
async function cleanupClinic(admin: Admin, clinicId: string): Promise<{ complete: boolean; deleted: Record<string, number>; error?: string }> {
  const deleted: Record<string, number> = { clinic: 0, sites: 0, media: 0, kv: 0, hostnames: 0 };
  const { data: row } = await admin.from("platform_r2_cleanups").select("cf_ids, hosts").eq("clinic_id", clinicId).maybeSingle();
  const c = cfConfig((k) => Deno.env.get(k));
  const ids: string[] = Array.isArray(row?.cf_ids) ? row.cf_ids : [];
  if (ids.length) {
    if (!c.token) return { complete: false, deleted, error: "cloudflare_token_missing" };
    const left: string[] = [];
    for (const id of ids) {
      if (await deleteHostname(c, id)) deleted.hostnames++;
      else left.push(id);
    }
    await admin.from("platform_r2_cleanups").update({ cf_ids: left }).eq("clinic_id", clinicId);
    if (Array.isArray(row?.hosts) && row.hosts.length) await turnstileDomains(c, [], row.hosts).catch(() => false);
    if (left.length) return { complete: false, deleted, error: "cloudflare_delete_failed" };
  }
  for (let i = 0; i < 5; i++) {
    const r = await workerCall(admin, "/_internal/purge", { clinic_id: clinicId });
    if (!r) return { complete: false, deleted, error: "worker_unavailable" };
    const d = (r.deleted ?? {}) as Record<string, number>;
    for (const k of ["clinic", "sites", "media"]) deleted[k] += Number(d[k] ?? 0);
    deleted.kv += Number(r.kv ?? 0);
    if (r.complete === true) return { complete: true, deleted };
  }
  return { complete: false, deleted, error: "more_left" };
}

/** Console: remove a clinic's custom domain (Cloudflare first, then the row; the Worker stops serving within a minute). */
async function domainRemove(admin: Admin, adminId: string, body: Record<string, unknown>) {
  if (!isUuid(body.id)) return fail(400, "invalid_input");
  const { data: d } = await admin.from("site_domains").select("*").eq("id", body.id).maybeSingle();
  if (!d) return fail(404, "not_found");
  const c = cfConfig((k) => Deno.env.get(k));
  for (const id of [d.cf_id, d.alt_cf_id].filter((x): x is string => typeof x === "string")) {
    if (!c.token) return fail(409, "cloudflare_token_missing");
    if (!(await deleteHostname(c, id))) return fail(502, "cloudflare_error");
  }
  if (d.status === "active") await turnstileDomains(c, [], [d.host, ...(d.alt_host ? [d.alt_host] : [])]).catch(() => false);
  await admin.from("site_domains").delete().eq("id", d.id);
  await log(admin, adminId, "site_domain_removed", d.org_id, { host: d.host, alt_host: d.alt_host, reason: typeof body.reason === "string" ? body.reason.slice(0, 200) : null });
  return json(200, { ok: true });
}

// ---- Growth engine (specs/016 US7) ----

async function isOwner(admin: Admin, adminId: string): Promise<boolean> {
  const { data } = await admin.from("platform_admins").select("is_owner").eq("user_id", adminId).maybeSingle();
  return data?.is_owner === true;
}

async function listTeam(admin: Admin) {
  const { data, error } = await admin.from("platform_admins")
    .select("user_id, display_name, passcode_hash, is_owner, locked_until, created_at").order("created_at");
  if (error) return fail(500, "server_error");
  const team = [];
  for (const row of data ?? []) {
    const u = await admin.auth.admin.getUserById(row.user_id as string);
    team.push({
      user_id: row.user_id,
      email: u.data.user?.email ?? null,
      display_name: row.display_name,
      has_passcode: row.passcode_hash != null,
      is_owner: row.is_owner,
      locked_until: row.locked_until,
    });
  }
  return json(200, { team });
}

// Owner only: add a Synapse admin by the e-mail of an existing account, or remove one.
async function setSystemAdmin(caller: Admin, admin: Admin, adminId: string, body: Record<string, unknown>) {
  if (!(await isOwner(admin, adminId))) return fail(403, "not_allowed");
  if (body.add === true) {
    const email = typeof body.email === "string" ? body.email.trim().toLowerCase() : "";
    const name = typeof body.display_name === "string" ? body.display_name.trim() : "";
    if (email.length < 3 || name.length < 2 || name.length > 60) return fail(400, "invalid_input");
    const { error } = await caller.rpc("admin_add_platform_admin", { p_email: email });
    if (error) return fail(400, /^[a-z_]+/.exec(error.message ?? "")?.[0] ?? "invalid_input");
    const { data: found } = await admin.rpc("platform_admin_lookup", { p_email: email });
    const userId = Array.isArray(found) && found[0] ? found[0].user_id : null;
    if (userId) await admin.from("platform_admins").update({ display_name: name }).eq("user_id", userId);
    await log(admin, adminId, "team_admin_added", null, { email, display_name: name });
    return json(200, { ok: true });
  }
  const userId = body.user_id;
  if (typeof userId !== "string" || !UUID.test(userId) || userId === adminId) return fail(400, "invalid_input");
  const { error } = await caller.rpc("admin_remove_platform_admin", { p_user: userId });
  if (error) return fail(400, "invalid_input");
  // Their clinic sign-ins stop working at once.
  const prefix = `synapse.${userId.slice(0, 8)}.`;
  const { data: members } = await admin.from("members").select("id, user_id").like("sign_in_name", `${prefix}%`);
  for (const m of members ?? []) {
    await admin.auth.admin.updateUserById(m.user_id as string, { ban_duration: "876000h" });
    await admin.from("members").update({ is_active: false, disabled_reason: "Synapse access removed" }).eq("id", m.id);
  }
  await log(admin, adminId, "team_admin_removed", null, { user_id: userId });
  return json(200, { ok: true });
}

// Owner only: set an admin's passcode (stored as a bcrypt hash; the lock is cleared).
async function setPasscode(admin: Admin, adminId: string, body: Record<string, unknown>) {
  if (!(await isOwner(admin, adminId))) return fail(403, "not_allowed");
  const userId = body.user_id;
  const passcode = typeof body.passcode === "string" ? body.passcode : "";
  if (typeof userId !== "string" || !UUID.test(userId)) return fail(400, "invalid_input");
  if (passcode.length < 8 || passcode.length > 64) return fail(400, "passcode_invalid");
  const hash = await bcrypt.hash(passcode, 10);
  const { data, error } = await admin.from("platform_admins")
    .update({ passcode_hash: hash, failed_tries: 0, locked_until: null }).eq("user_id", userId).select("user_id");
  if (error) return fail(500, "server_error");
  if (!data || data.length === 0) return fail(404, "not_found");
  await log(admin, adminId, "team_passcode_set", null, { user_id: userId });
  return json(200, { ok: true });
}

async function connectWhatsapp(admin: Admin, adminId: string, body: Record<string, unknown>) {
  const orgId = body.org_id;
  if (typeof orgId !== "string" || !UUID.test(orgId)) return fail(400, "invalid_input");
  const str = (k: string) => (typeof body[k] === "string" ? (body[k] as string).trim() : "");
  const expires = str("token_expires_at");
  const { data, error } = await admin.rpc("platform_connect_whatsapp", {
    p_org: orgId,
    p_phone_number_id: str("phone_number_id"),
    p_business_id: str("business_id"),
    p_display_phone: str("display_phone"),
    p_token: str("token"),
    p_app_secret: str("app_secret"),
    p_token_expires_at: expires ? new Date(expires).toISOString() : null,
  });
  if (error) {
    const code = /^[a-z_]+/.exec(error.message ?? "")?.[0];
    return fail(400, code === "number_in_use" ? "number_in_use" : "invalid_input");
  }
  // Never log the keys: only which number was connected.
  await log(admin, adminId, "whatsapp_connected", orgId, { phone_number_id: str("phone_number_id") });
  return json(200, {
    connection_id: data.connection_id,
    receiving_address: `${Deno.env.get("SUPABASE_URL")}/functions/v1/wa-webhook/${data.clinic_key}`,
    verify_token: data.verify_token,
  });
}

async function disconnectWhatsapp(admin: Admin, adminId: string, body: Record<string, unknown>) {
  const orgId = body.org_id;
  if (typeof orgId !== "string" || !UUID.test(orgId)) return fail(400, "invalid_input");
  const { error } = await admin.rpc("platform_disconnect_whatsapp", { p_org: orgId });
  if (error) return fail(500, "server_error");
  await log(admin, adminId, "whatsapp_disconnected", orgId, {});
  return json(200, { ok: true });
}

async function whatsappStatus(admin: Admin, body: Record<string, unknown>) {
  const orgId = body.org_id;
  if (typeof orgId !== "string" || !UUID.test(orgId)) return fail(400, "invalid_input");
  const { data } = await admin.from("channel_connections")
    .select("id, phone_number_id, display_phone, status, broken_reason, quality, messaging_limit, token_expires_at, checked_at, free_service_used")
    .eq("org_id", orgId).eq("channel", "whatsapp").is("deleted_at", null).maybeSingle();
  return json(200, { connection: data ?? null });
}

async function getAppConfig(admin: Admin) {
  const { data, error } = await admin.from("app_config").select("org_id, switches, min_version, message_en, message_ar, updated_at");
  if (error) return fail(500, "server_error");
  return json(200, { rows: data ?? [] });
}

async function setAppConfig(admin: Admin, adminId: string, body: Record<string, unknown>) {
  const orgId = body.org_id === null || body.org_id === undefined ? null : body.org_id;
  if (orgId !== null && (typeof orgId !== "string" || !UUID.test(orgId))) return fail(400, "invalid_input");
  const minVersion = typeof body.min_version === "string" ? body.min_version.trim() : "";
  if (minVersion && !/^[0-9]+\.[0-9]+\.[0-9]+$/.test(minVersion)) return fail(400, "invalid_input");
  const switches = body.switches && typeof body.switches === "object" ? body.switches : {};
  const { error } = await admin.rpc("platform_set_app_config", {
    p_org: orgId,
    p_switches: switches,
    p_min_version: minVersion,
    p_message_en: typeof body.message_en === "string" ? body.message_en.trim().slice(0, 300) : "",
    p_message_ar: typeof body.message_ar === "string" ? body.message_ar.trim().slice(0, 300) : "",
  });
  if (error) return fail(400, "invalid_input");
  await log(admin, adminId, "app_config_set", orgId as string | null, { switches, min_version: minVersion || null });
  return json(200, { ok: true });
}

// ---- Growth engine platform (specs/017 US7) ----

const isUuid = (v: unknown): v is string => typeof v === "string" && UUID.test(v);
const uuidOrNull = (v: unknown) => (isUuid(v) ? v : null);
const text = (v: unknown, max: number) => (typeof v === "string" && v.trim() ? v.trim().slice(0, max) : null);

// Calls a database function as the caller (it checks who may and writes platform_audit); its refusal code comes
// back as { code }.
async function rpc(caller: Admin, fn: string, args: Record<string, unknown>, key: string) {
  const { data, error } = await caller.rpc(fn, args);
  if (error) {
    const code = /^[a-z_]+/.exec(error.message ?? "")?.[0] ?? "server_error";
    const known = ["not_allowed", "not_found", "invalid_value", "invalid_input", "key_taken", "reason_required",
      "name_taken", "name_reserved", "name_invalid", "template_has_image", "template_has_phone"];
    return fail(code === "not_allowed" ? 403 : code === "not_found" ? 404 : 400,
      known.includes(code) ? code : "server_error");
  }
  return json(200, { [key]: data ?? (key === "ok" ? true : null) });
}
