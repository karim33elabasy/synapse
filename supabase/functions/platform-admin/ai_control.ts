// platform-admin: the AI control panels of the console (owner request 2026-12; migration 20270607010000_platform_ai_control).
//   Website assistant "Bo": bo_settings_get, bo_settings_set {settings, note?}, bo_try {message, history?, settings?},
//     bo_files_list, bo_file_add {name, data}, bo_file_url_add {url}, bo_file_refresh {id}, bo_file_set {id, enabled},
//     bo_file_delete {id}.
//   Clinics' AI agent: agent_ctl_get, agent_ctl_set {settings, note?}, agent_clinics {period?}, agent_clinic_set {org_id, ...},
//     agent_try {org_id, messages}.
//   Both: ai_versions {scope}, ai_version_get {scope, version}, ai_version_restore {scope, version}.
// The caller is already a verified platform admin (index.ts). The database functions write the version row and the
// platform_audit row in the same transaction as the change. Everything outside (database, model, R2, web pages) sits behind
// `AiCtl`, so the tests mock it. Errors are { code } only.
import {
  BO_MODELS, buildPrompt, type BoSettings, callGemini, FALLBACK_REPLY, FILE_BUDGET, MAX_PRESETS, parseModelOutput, PLATFORM_RULES,
  resolveSettings, selectKnowledge, type Turn,
} from "../_shared/bo.ts";
import { extractFile, fetchPage, MAX_FILE } from "../_shared/doc_text.ts";
import { AGENT_SAFETY_RULES } from "../_shared/meta_platform.ts";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export const MAX_FILES = 40;
export const MAX_TOTAL_CHARS = 1_500_000;

type Json = Record<string, unknown>;
const json = (status: number, body: Json) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
const fail = (status: number, code: string) => json(status, { code });

export type FileRow = {
  id: string; name: string; kind: string; mime: string | null; bytes: number; r2_key: string | null; source_url: string | null;
  chars: number; enabled: boolean; status: string; error: string | null; created_at: string; updated_at: string; content?: string;
};

/** Everything the actions need from outside. */
export interface AiCtl {
  adminId: string;
  /** a platform_audit row (never fails the action) */
  audit(action: string, detail: Json): Promise<void>;
  /** database */
  db: {
    rpc(fn: string, args: Json): Promise<{ data: unknown; error: { message: string } | null }>;
    boSettings(): Promise<Json | null>;
    aiSettingsModel(): Promise<string>;
    listFiles(withContent: boolean): Promise<FileRow[]>;
    getFile(id: string): Promise<FileRow | null>;
    insertFile(row: Json): Promise<FileRow>;
    updateFile(id: string, patch: Json): Promise<boolean>;
    deleteFile(id: string): Promise<boolean>;
    agentPlatform(): Promise<Json | null>;
    emails(ids: string[]): Promise<Record<string, string>>;
    versions(scope: string): Promise<{ version: number; note: string | null; changed_by: string | null; changed_at: string }[]>;
    version(scope: string, version: number): Promise<Json | null>;
  };
  aiKey(): Promise<string | null>;
  model: typeof callGemini;
  /** PDF text through the model (base64 in). */
  pdfText(key: string, base64: string): Promise<string>;
  r2: { put(key: string, bytes: Uint8Array, mime: string): Promise<boolean>; del(key: string): Promise<boolean> };
  page: typeof fetchPage;
  /** The clinics' agent test (ai-agent platform_test), nothing is sent to Meta. */
  agentTest(body: Json): Promise<Response>;
}

// ---- validation ---------------------------------------------------------------------------------------------------------

const EMAIL = /^[^\s@<>]+@[^\s@<>]+\.[^\s@<>]{2,}$/;
const isInt = (v: unknown, lo: number, hi: number) => typeof v === "number" && Number.isInteger(v) && v >= lo && v <= hi;
const isNum = (v: unknown, lo: number, hi: number) => typeof v === "number" && Number.isFinite(v) && v >= lo && v <= hi;
const isStr = (v: unknown, max: number) => typeof v === "string" && v.length <= max;
// Control characters other than tab / new line are never kept in text the owner types.
// deno-lint-ignore no-control-regex
const tidy = (v: string) => v.replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f]/g, "").replace(/\r\n?/g, "\n");

/** The Bo settings the owner sent, cleaned; null when any value is out of range. Only the keys present are returned. */
export function cleanBoSettings(v: unknown): Json | null {
  if (!v || typeof v !== "object" || Array.isArray(v)) return null;
  const o = v as Json;
  const out: Json = {};
  const bool = (k: string) => {
    if (!(k in o)) return true;
    if (typeof o[k] !== "boolean") return false;
    out[k] = o[k];
    return true;
  };
  const text = (k: string, max: number) => {
    if (!(k in o)) return true;
    if (!isStr(o[k], max)) return false;
    out[k] = tidy(o[k] as string).trim();
    return true;
  };
  const int = (k: string, lo: number, hi: number) => {
    if (!(k in o)) return true;
    if (!isInt(o[k], lo, hi)) return false;
    out[k] = o[k];
    return true;
  };
  const ok = ["enabled", "reply_in_visitor_language", "offer_demo", "collect_leads", "allow_emoji"].every(bool) &&
    text("system_knowledge", 20000) && text("persona", 3000) && text("always_rules", 2000) && text("never_rules", 2000) &&
    text("greeting", 300) && int("daily_message_cap", 0, 100000) && int("per_session_cap", 1, 1000) &&
    int("max_tokens", 100, 2000) && int("history_limit", 2, 20) && int("per_minute_cap", 1, 60);
  if (!ok) return null;
  if ("temperature" in o) {
    if (!isNum(o.temperature, 0, 1.2)) return null;
    out.temperature = Math.round((o.temperature as number) * 100) / 100;
  }
  if ("model" in o) {
    const m = o.model == null ? "" : o.model;
    if (typeof m !== "string" || (m !== "" && !BO_MODELS.some((x) => x.id === m))) return null;
    out.model = m;
  }
  if ("notify_email" in o) {
    const e = typeof o.notify_email === "string" ? o.notify_email.trim() : "";
    if (e !== "" && (e.length > 200 || !EMAIL.test(e))) return null;
    out.notify_email = e;
  }
  return out;
}

/** The clinic agent's platform settings, cleaned; null when any value is out of range. */
export function cleanAgentSettings(v: unknown): Json | null {
  if (!v || typeof v !== "object" || Array.isArray(v)) return null;
  const o = v as Json;
  const out: Json = {};
  if ("guidance" in o) {
    if (!isStr(o.guidance, 3000)) return null;
    out.guidance = tidy(o.guidance as string).trim();
  }
  if ("temperature" in o) {
    if (!isNum(o.temperature, 0, 1.2)) return null;
    out.temperature = Math.round((o.temperature as number) * 100) / 100;
  }
  if ("max_tokens" in o) {
    if (!isInt(o.max_tokens, 100, 1500)) return null;
    out.max_tokens = o.max_tokens;
  }
  if ("enabled" in o) {
    if (typeof o.enabled !== "boolean") return null;
    out.enabled = o.enabled;
  }
  if ("test_daily" in o) {
    if (!isInt(o.test_daily, 0, 1000)) return null;
    out.test_daily = o.test_daily;
  }
  if ("models" in o) {
    const m = o.models as Json;
    if (!m || typeof m !== "object") return null;
    const mm: Json = {};
    for (const k of ["reply", "smart"]) {
      if (!(k in m)) continue;
      if (typeof m[k] !== "string" || !/^[a-z0-9][a-z0-9.\-]{2,79}$/.test(m[k] as string)) return null;
      mm[k] = m[k];
    }
    out.models = mm;
  }
  if ("quota" in o) {
    const q = o.quota as Json;
    if (!q || typeof q !== "object") return null;
    const qq: Json = {};
    for (const k of ["messages", "comments", "daily_messages"]) {
      if (!(k in q)) continue;
      if (q[k] !== null && !isInt(q[k], 0, 1_000_000)) return null;
      qq[k] = q[k];
    }
    if ("warn_pct" in q) {
      if (!isInt(q.warn_pct, 1, 100)) return null;
      qq.warn_pct = q.warn_pct;
    }
    if ("hard_stop" in q) {
      if (typeof q.hard_stop !== "boolean") return null;
      qq.hard_stop = q.hard_stop;
    }
    if ("usd_month" in q) {
      if (q.usd_month !== null && !isNum(q.usd_month, 0, 100000)) return null;
      qq.usd_month = q.usd_month;
    }
    out.quota = qq;
  }
  if ("defaults" in o) {
    const d = o.defaults as Json;
    if (!d || typeof d !== "object" || Array.isArray(d)) return null;
    const dd: Json = {};
    const enums: Record<string, string[]> = {
      reply_mode: ["always", "schedule", "outside_hours"], tone: ["friendly", "formal", "brief"],
      dialect: ["auto", "egyptian", "gulf", "msa", "english"],
    };
    for (const [k, vals] of Object.entries(enums)) {
      if (!(k in d)) continue;
      if (typeof d[k] !== "string" || !vals.includes(d[k] as string)) return null;
      dd[k] = d[k];
    }
    if ("handover_after_unknown" in d) {
      if (!isInt(d.handover_after_unknown, 1, 5)) return null;
      dd.handover_after_unknown = d.handover_after_unknown;
    }
    if ("pause_minutes" in d) {
      if (!isInt(d.pause_minutes, 5, 1440)) return null;
      dd.pause_minutes = d.pause_minutes;
    }
    if ("auto_pause" in d) {
      if (typeof d.auto_pause !== "boolean") return null;
      dd.auto_pause = d.auto_pause;
    }
    out.defaults = dd;
  }
  return out;
}

/** Per-clinic override, cleaned (keys present only). */
export function cleanClinicOverride(o: Json): Json | null {
  const out: Json = {};
  if ("force_off" in o) {
    if (typeof o.force_off !== "boolean") return null;
    out.force_off = o.force_off;
  }
  if ("force_off_reason" in o) {
    if (o.force_off_reason != null && !isStr(o.force_off_reason, 200)) return null;
    out.force_off_reason = o.force_off_reason == null ? "" : tidy(o.force_off_reason as string).trim();
  }
  if ("model" in o) {
    const m = o.model == null ? "" : o.model;
    if (typeof m !== "string" || (m !== "" && !/^[a-z0-9][a-z0-9.\-]{2,79}$/.test(m))) return null;
    out.model = m;
  }
  if ("temperature" in o) {
    if (o.temperature !== null && !isNum(o.temperature, 0, 1.2)) return null;
    out.temperature = o.temperature;
  }
  if ("max_tokens" in o) {
    if (o.max_tokens !== null && !isInt(o.max_tokens, 100, 1500)) return null;
    out.max_tokens = o.max_tokens;
  }
  for (const k of ["quota_messages", "quota_comments"]) {
    if (!(k in o)) continue;
    if (o[k] !== null && !isInt(o[k], 0, 1_000_000)) return null;
    out[k] = o[k];
  }
  return out;
}

const dbFail = (e: { message: string } | null) => e?.message?.includes("invalid_input") || e?.message?.includes("check constraint") ? fail(400, "invalid_input") : e?.message?.includes("not_found") ? fail(404, "not_found") : fail(500, "server_error");

const publicFile = (f: FileRow): FileRow => {
  const { content: _c, r2_key: _k, ...rest } = f;
  return { ...rest, r2_key: f.r2_key ? "stored" : null } as FileRow;
};

// ---- actions -------------------------------------------------------------------------------------------------------------

export const AI_ACTIONS = new Set([
  "bo_settings_get", "bo_settings_set", "bo_try", "bo_files_list", "bo_file_add", "bo_file_url_add", "bo_file_refresh", "bo_file_set",
  "bo_file_delete", "agent_ctl_get", "agent_ctl_set", "agent_clinics", "agent_clinic_set", "agent_try", "ai_versions", "ai_version_get",
  "ai_version_restore",
]);

/** Runs one action; null when the action is not one of these. */
export async function aiControl(action: string, body: Json, c: AiCtl): Promise<Response | null> {
  if (!AI_ACTIONS.has(action)) return null;
  const scope = body.scope === "agent" ? "agent" : body.scope === "bo" ? "bo" : null;
  switch (action) {
    case "bo_settings_get": {
      const s = await c.db.boSettings();
      if (!s) return fail(500, "server_error");
      const files = await c.db.listFiles(false);
      return json(200, {
        settings: s, platform_rules: PLATFORM_RULES, models: BO_MODELS, presets: MAX_PRESETS,
        default_model: await c.db.aiSettingsModel(), files_budget: FILE_BUDGET,
        files_enabled: files.filter((f) => f.enabled && f.status === "ready").length,
      });
    }
    case "bo_settings_set": {
      const s = cleanBoSettings(body.settings);
      if (!s || Object.keys(s).length === 0) return fail(400, "invalid_input");
      const note = typeof body.note === "string" ? body.note.slice(0, 200) : "";
      const r = await c.db.rpc("site_chat_settings_apply", { p_admin: c.adminId, p: s, p_note: note });
      if (r.error) return dbFail(r.error);
      return json(200, { ok: true, version: r.data });
    }
    case "bo_try": {
      const message = typeof body.message === "string" ? tidy(body.message).trim() : "";
      if (!message || [...message].length > 1000) return fail(400, "invalid_input");
      const hist: Turn[] = [];
      if (body.history !== undefined) {
        if (!Array.isArray(body.history) || body.history.length > 12) return fail(400, "invalid_input");
        for (const h of body.history as Json[]) {
          if (!h || (h.role !== "visitor" && h.role !== "assistant") || typeof h.content !== "string" || h.content.length > 1600) return fail(400, "invalid_input");
          hist.push({ role: h.role, content: h.content });
        }
      }
      const saved = await c.db.boSettings();
      if (!saved) return fail(500, "server_error");
      let draft: Json = {};
      if (body.settings !== undefined) {
        const d = cleanBoSettings(body.settings);
        if (!d) return fail(400, "invalid_input");
        draft = d;
      }
      const merged = { ...saved, ...draft, model: ("model" in draft ? draft.model : saved.model) || null } as unknown as BoSettings;
      const key = await c.aiKey();
      if (!key) return fail(409, "ai_no_key");
      const cfg = resolveSettings(merged);
      const files = await c.db.listFiles(true);
      const filesText = selectKnowledge(files.filter((f) => f.enabled && f.status === "ready").map((f) => ({ name: f.name, text: f.content ?? "" })), message);
      const system = buildPrompt(merged, filesText);
      const model = cfg.model ?? await c.db.aiSettingsModel();
      const turns: Turn[] = [...hist, { role: "visitor", content: message }];
      try {
        const g = await c.model(key, system, turns, { model, temperature: cfg.temperature, maxTokens: cfg.max_tokens });
        const p = parseModelOutput(g.text);
        if (!p) return json(200, { reply: FALLBACK_REPLY, lead: null, failed: true, model });
        return json(200, {
          reply: p.reply, lead: cfg.collect_leads ? p.lead : null, model, tokens_in: g.tokensIn, tokens_out: g.tokensOut,
          prompt_chars: system.length, files_used: files.filter((f) => f.enabled && f.status === "ready").length,
        });
      } catch (_) {
        return fail(502, "ai_failed");
      }
    }
    case "bo_files_list": {
      const files = await c.db.listFiles(false);
      const total = files.filter((f) => f.enabled && f.status === "ready").reduce((n, f) => n + f.chars, 0);
      return json(200, { files: files.map(publicFile), enabled_chars: total, budget_chars: FILE_BUDGET, max_files: MAX_FILES });
    }
    case "bo_file_add": {
      const name = typeof body.name === "string" ? body.name.replace(/[\\/]/g, "_").trim().slice(0, 200) : "";
      const data = typeof body.data === "string" ? body.data : "";
      if (!name || !data) return fail(400, "invalid_input");
      if (data.length > Math.ceil(MAX_FILE * 4 / 3) + 8) return fail(413, "too_large");
      let bytes: Uint8Array;
      try {
        bytes = Uint8Array.from(atob(data), (ch) => ch.charCodeAt(0));
      } catch {
        return fail(400, "invalid_input");
      }
      const limit = await filesLimit(c);
      if (limit) return limit;
      const key = await c.aiKey();
      let ex;
      try {
        ex = await extractFile(name, bytes, async (b64) => {
          if (!key) throw new Error("ai_no_key");
          return await c.pdfText(key, b64);
        });
      } catch (e) {
        const m = String((e as Error)?.message ?? "");
        if (m === "too_large") return fail(413, "too_large");
        if (m === "ai_no_key") return fail(409, "ai_no_key");
        if (m === "invalid_input") return fail(400, "invalid_input");
        return fail(422, "unreadable");
      }
      if (!ex.text) return fail(422, "empty_file");
      const id = crypto.randomUUID();
      const safe = name.replace(/[^A-Za-z0-9._-]/g, "_").slice(0, 100) || "file";
      const r2key = `platform/site-chat-knowledge/${id}/${safe}`;
      const stored = await c.r2.put(r2key, bytes, ex.mime);
      const row = await c.db.insertFile({
        id, name, kind: "file", mime: ex.mime, bytes: bytes.length, r2_key: stored ? r2key : null, content: ex.text,
        chars: ex.text.length, enabled: true, status: "ready", created_by: c.adminId,
      });
      await c.audit("bo_file_add", { id, name, bytes: bytes.length, stored });
      return json(200, { file: publicFile(row), original_stored: stored });
    }
    case "bo_file_url_add": {
      const url = typeof body.url === "string" ? body.url.trim().slice(0, 500) : "";
      if (!url) return fail(400, "invalid_input");
      const limit = await filesLimit(c);
      if (limit) return limit;
      let page;
      try {
        page = await c.page(url);
      } catch (e) {
        const m = String((e as Error)?.message ?? "");
        return m === "invalid_url" ? fail(400, "invalid_url") : m === "too_large" ? fail(413, "too_large")
          : m === "unsupported_type" ? fail(422, "unsupported_type") : fail(502, "fetch_failed");
      }
      if (!page.text) return fail(422, "empty_file");
      const id = crypto.randomUUID();
      const bytes = new TextEncoder().encode(page.text);
      const r2key = `platform/site-chat-knowledge/${id}/page.txt`;
      const stored = await c.r2.put(r2key, bytes, "text/plain");
      const row = await c.db.insertFile({
        id, name: page.title || new URL(page.url).hostname, kind: "url", mime: "text/html", bytes: bytes.length, r2_key: stored ? r2key : null,
        source_url: page.url, content: page.text, chars: page.text.length, enabled: true, status: "ready", created_by: c.adminId,
      });
      await c.audit("bo_file_add", { id, url: page.url, stored });
      return json(200, { file: publicFile(row), original_stored: stored });
    }
    case "bo_file_refresh": {
      if (typeof body.id !== "string" || !UUID.test(body.id)) return fail(400, "invalid_input");
      const f = await c.db.getFile(body.id);
      if (!f) return fail(404, "not_found");
      if (f.kind !== "url" || !f.source_url) return fail(400, "invalid_input");
      let page;
      try {
        page = await c.page(f.source_url);
      } catch (_) {
        return fail(502, "fetch_failed");
      }
      if (!page.text) return fail(422, "empty_file");
      const bytes = new TextEncoder().encode(page.text);
      if (f.r2_key) await c.r2.put(f.r2_key, bytes, "text/plain");
      await c.db.updateFile(f.id, { content: page.text, chars: page.text.length, bytes: bytes.length, status: "ready", error: null, updated_at: new Date().toISOString() });
      await c.audit("bo_file_refresh", { id: f.id });
      return json(200, { ok: true, chars: page.text.length });
    }
    case "bo_file_set": {
      if (typeof body.id !== "string" || !UUID.test(body.id) || typeof body.enabled !== "boolean") return fail(400, "invalid_input");
      if (!(await c.db.updateFile(body.id, { enabled: body.enabled, updated_at: new Date().toISOString() }))) return fail(404, "not_found");
      await c.audit("bo_file_set", { id: body.id, enabled: body.enabled });
      return json(200, { ok: true });
    }
    case "bo_file_delete": {
      if (typeof body.id !== "string" || !UUID.test(body.id)) return fail(400, "invalid_input");
      const f = await c.db.getFile(body.id);
      if (!f) return fail(404, "not_found");
      // The original goes first: when R2 refuses, the row stays so the owner can try again (no orphan object).
      if (f.r2_key && !(await c.r2.del(f.r2_key))) return fail(502, "storage_unavailable");
      await c.db.deleteFile(f.id);
      await c.audit("bo_file_delete", { id: f.id, name: f.name });
      return json(200, { ok: true });
    }
    case "agent_ctl_get": {
      const p = await c.db.agentPlatform();
      if (!p) return fail(500, "server_error");
      const key = await c.aiKey();
      return json(200, { ...p, safety_rules: AGENT_SAFETY_RULES, models: BO_MODELS, presets: { short: 200, normal: 400, detailed: 800 }, has_key: !!key });
    }
    case "agent_ctl_set": {
      const s = cleanAgentSettings(body.settings);
      if (!s || Object.keys(s).length === 0) return fail(400, "invalid_input");
      const note = typeof body.note === "string" ? body.note.slice(0, 200) : "";
      const r = await c.db.rpc("platform_ai_agent_apply", { p_admin: c.adminId, p: s, p_note: note });
      if (r.error) return dbFail(r.error);
      return json(200, { ok: true, version: r.data });
    }
    case "agent_clinics": {
      const period = typeof body.period === "string" && /^\d{4}-\d{2}-\d{2}$/.test(body.period) ? body.period : null;
      const r = await c.db.rpc("platform_ai_clinics", { p_period: period });
      if (r.error) return fail(500, "server_error");
      return json(200, { clinics: r.data ?? [] });
    }
    case "agent_clinic_set": {
      if (typeof body.org_id !== "string" || !UUID.test(body.org_id)) return fail(400, "invalid_input");
      const o = cleanClinicOverride(body);
      if (!o || Object.keys(o).length === 0) return fail(400, "invalid_input");
      const r = await c.db.rpc("platform_ai_clinic_apply", { p_admin: c.adminId, p_org: body.org_id, p: o });
      if (r.error) return dbFail(r.error);
      return json(200, { ok: true, override: r.data });
    }
    case "agent_try": {
      if (typeof body.org_id !== "string" || !UUID.test(body.org_id)) return fail(400, "invalid_input");
      if (!Array.isArray(body.messages) || body.messages.length === 0 || body.messages.length > 12) return fail(400, "invalid_input");
      return await c.agentTest({ action: "platform_test", org_id: body.org_id, messages: body.messages });
    }
    case "ai_versions": {
      if (!scope) return fail(400, "invalid_input");
      const rows = await c.db.versions(scope);
      const emails = await c.db.emails([...new Set(rows.map((r) => r.changed_by).filter((x): x is string => !!x))]);
      return json(200, { versions: rows.map((r) => ({ version: r.version, note: r.note, changed_at: r.changed_at, by: r.changed_by ? emails[r.changed_by] ?? "an admin" : "system" })) });
    }
    case "ai_version_get": {
      if (!scope || !isInt(body.version, 1, 1_000_000)) return fail(400, "invalid_input");
      const s = await c.db.version(scope, body.version as number);
      return s ? json(200, { snapshot: s }) : fail(404, "not_found");
    }
    case "ai_version_restore": {
      if (!scope || !isInt(body.version, 1, 1_000_000)) return fail(400, "invalid_input");
      const r = await c.db.rpc(scope === "bo" ? "site_chat_settings_restore" : "platform_ai_agent_restore", { p_admin: c.adminId, p_version: body.version });
      if (r.error) return dbFail(r.error);
      return json(200, { ok: true, version: r.data });
    }
  }
  return null;
}

async function filesLimit(c: AiCtl): Promise<Response | null> {
  const files = await c.db.listFiles(false);
  if (files.length >= MAX_FILES) return fail(409, "limit_reached");
  if (files.reduce((n, f) => n + f.chars, 0) >= MAX_TOTAL_CHARS) return fail(409, "limit_reached");
  return null;
}
