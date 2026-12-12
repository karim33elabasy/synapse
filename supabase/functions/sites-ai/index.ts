// sites-ai (spec 024 US7, T047, FR-012): the AI first draft of a page and the rewrite of one section, with Gemini.
// Deployed with verify_jwt OFF, like ai-rate and sites-public: the function checks its callers itself, because the
// editor's calls come through the Worker with the editor session, not a member JWT. Two doors, nothing else:
//   * the app: `Authorization: Bearer <member JWT>` (checked with auth.getUser) and `org_id` in the body; SQL
//     `site_ai_begin` checks `sites.edit` as that member;
//   * the editor, through the Worker (`POST /_admin/ai`): headers `x-sites-secret` (the Worker's secret, checked in SQL),
//     `x-editor-session` (the session token) and `x-site-host`; SQL `site_editor_more(..., 'ai_begin')` checks the session,
//     its site = the host, the member and `sites.edit`.
// No caller -> 401 {code: "unauthorized"}. Body <= 16 KB:
//   {action: "quota"}                                              -> {quota}
//   {action: "draft_page", kind: home|page|landing, prompt <= 500, image?}
//                                                                  -> {ok, title, draft {schema: 2, sections}, notes, quota}
//   {action: "draft_section", prompt <= 500, image?}                -> {ok, section (a v2 section node), notes, quota}
//     (spec 025 "build me a section": `image` = a media path of the site the owner picked; counted as draft_page / section)
//   {action: "rewrite_section", mode: improve|shorten|translate, from?, to?, section}
//                                                                  -> {ok, section, notes, quota}
//   {action: "restyle_section", mode: style|mobile, prompt <= 500, section (a v2 section node)}
//                                                                  -> {ok, section, notes, quota}
//     (spec 025 Phase C "restyle this section" / "make a better phone version": styles only, by node id; texts, pictures,
//     links and structure never change; `mobile` writes phone / tablet only; counted as rewrite_section restyle|mobile)
//   draft_page (spec 025 Phase C "build me a whole page"): the model also gets the platform library's designs as structure
//     examples (AI_EXAMPLES, texts blanked) and, with `image`, the picture's size and description (never its bytes).
// Errors {code}: invalid_input 400, unauthorized 401, not_allowed 403, needs_site 404, quota_day / quota_month 429,
// try_again 502 (the answer did not pass the check: nothing kept), ai_off / ai_busy / no_key / design_data_unavailable 503,
// server_error 500.
//
// Safety: the Gemini key comes from Vault (`ai_key`, service role) and goes in a header, never to a caller or a log.
// The system text fixes the task; the clinic's public data (`_site_data`: no patient data) and the owner's words are
// fenced data in the user turn. The answer is JSON checked by `cleanAiDraft` / `cleanAiSection` (bundled from
// sites/src/ai.ts + schema.ts: the same `validateSite` as the Worker; load.ts fetches it from the platform's static host
// and uses it only when its SHA-256 is the one in site_ai.js, else 503 design_data_unavailable): library sections and
// fields only, no markup, no links, no unknown {tokens}, no images, medical promises removed with a note; anything left
// invalid ->
// the whole answer is refused. Nothing is saved or published here: the editor shows the draft, the member accepts it.
// Every call is counted in site_ai_usage (the clinic's day / month allowance), ai_usage (the key's daily budget) and
// logged in ai_calls (purpose site_draft / site_rewrite) like ai-rate.
import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";
import { type SiteAi, siteAi } from "./load.ts";

const GEMINI = "https://generativelanguage.googleapis.com/v1beta/models";
const MODEL = /^[a-z0-9][a-z0-9.\-]{2,79}$/;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const SESSION = /^[0-9a-f]{64}$/;
const HOST = /^[a-z0-9.-]{4,120}$/;
const LANG = /^[a-z]{2,3}$/;
const MAX_BODY = 16 * 1024;
const CALL_TIMEOUT_MS = 45_000;
const REWRITE_TYPES = ["hero", "text", "services", "doctors", "hours", "offer", "faq", "form", "booking", "whatsapp", "contact", "footer", "gallery"];

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json", "cache-control": "no-store" } });
const fail = (status: number, code: string, extra: Record<string, unknown> = {}) => json(status, { code, ...extra });

const SQL_CODES: Record<string, number> = {
  not_allowed: 403, needs_site: 404, invalid_value: 400, quota_day: 429, quota_month: 429, ai_off: 503,
  unauthorized: 401, not_found: 401,
};

type Begin = {
  usage_id: string;
  model: string;
  site: { id: string; subdomain: string; default_lang: string; extra_langs: string[] };
  languages: { code: string }[];
  data: Record<string, unknown> | null;
  quota: Record<string, number>;
  /** spec 025: the site's media paths (draft_page / section) and, since Phase C, their size and description. */
  media?: string[] | null;
  media_info?: Record<string, { w?: number; h?: number; alt?: string | null }> | null;
};

class Refusal extends Error {
  constructor(public status: number, public code: string) {
    super(code);
  }
}

function sqlRefusal(message: string | undefined): Refusal {
  const code = Object.keys(SQL_CODES).find((c) => (message ?? "") === c || (message ?? "").includes(c));
  return code ? new Refusal(SQL_CODES[code], code === "not_found" ? "unauthorized" : code === "invalid_value" ? "invalid_input" : code)
    : new Refusal(500, "server_error");
}

/** The caller's way into SQL: the member's own client, or PostgREST with the Worker's secret and the session. */
type Door = { rpc: (fn: "begin" | "quota", args: Record<string, unknown>) => Promise<unknown> };

async function doorFor(req: Request, body: Record<string, unknown>, url: string, anon: string): Promise<Door> {
  const secret = req.headers.get("x-sites-secret");
  if (secret !== null) {
    const session = req.headers.get("x-editor-session") ?? "";
    const host = (req.headers.get("x-site-host") ?? "").toLowerCase();
    if (secret.length < 32 || secret.length > 200 || !SESSION.test(session) || !HOST.test(host)) throw new Refusal(401, "unauthorized");
    return {
      rpc: async (fn, args) => {
        const r = await fetch(`${url}/rest/v1/rpc/site_editor_more`, {
          method: "POST",
          headers: { apikey: anon, "content-type": "application/json", "x-sites-secret": secret },
          body: JSON.stringify({ p_session: session, p_host: host, p_action: fn === "begin" ? "ai_begin" : "ai_quota", p_args: args }),
        });
        const data = await r.json().catch(() => null);
        if (r.ok) return data;
        throw sqlRefusal((data as { message?: string } | null)?.message);
      },
    };
  }
  const auth = req.headers.get("authorization") ?? "";
  if (!/^Bearer [A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$/.test(auth)) throw new Refusal(401, "unauthorized");
  const caller = createClient(url, anon, {
    global: { headers: { Authorization: auth } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: u, error: ue } = await caller.auth.getUser();
  if (ue || !u.user) throw new Refusal(401, "unauthorized");
  const org = body.org_id;
  if (typeof org !== "string" || !UUID.test(org)) throw new Refusal(400, "invalid_input");
  return {
    rpc: async (fn, args) => {
      const { data, error } = fn === "begin"
        ? await caller.rpc("site_ai_begin", { p_org: org, p_action: args.action, p_kind: args.kind })
        : await caller.rpc("site_ai_quota", { p_org: org });
      if (error) throw sqlRefusal(error.message);
      return data;
    },
  };
}

/** Checks the request before anything is counted: an invalid request never uses the allowance. */
function checkInput(A: SiteAi, b: Record<string, unknown>): { action: string; kind: string } {
  const { AI_PROMPT_MAX, LIBRARY, MEDIA_PATH, validateSite } = A;
  if (b.action === "draft_page" || b.action === "draft_section") {
    const p = typeof b.prompt === "string" ? b.prompt.trim() : "";
    if ((b.action === "draft_page" && !["home", "page", "landing"].includes(String(b.kind))) || p.length < 3 || [...p].length > AI_PROMPT_MAX) {
      throw new Refusal(400, "invalid_input");
    }
    if (b.image !== undefined && b.image !== null && (typeof b.image !== "string" || !MEDIA_PATH.test(b.image))) throw new Refusal(400, "invalid_input");
    // One section is counted on the clinic's AI allowance as a draft of kind `section`.
    return b.action === "draft_section" ? { action: "draft_page", kind: "section" } : { action: "draft_page", kind: String(b.kind) };
  }
  if (b.action === "restyle_section") {
    const mode = String(b.mode);
    const p = typeof b.prompt === "string" ? b.prompt.trim() : "";
    if (!["style", "mobile"].includes(mode) || [...p].length > AI_PROMPT_MAX || (mode === "style" && p.length < 2)) throw new Refusal(400, "invalid_input");
    const s = b.section as Record<string, unknown> | undefined;
    if (!s || typeof s !== "object" || s.type !== "section") throw new Refusal(400, "invalid_input");
    const v = validateSite({ subdomain: "check", default_lang: "ar", extra_langs: ["en"] }, [{ slug: "", kind: "home", title: {}, draft: { schema: 2, sections: [s] } }]);
    if (!v.ok) throw new Refusal(400, "invalid_input");
    return { action: "rewrite_section", kind: mode === "style" ? "restyle" : "mobile" };
  }
  if (b.action === "rewrite_section") {
    const mode = String(b.mode);
    if (!["improve", "shorten", "translate"].includes(mode)) throw new Refusal(400, "invalid_input");
    if (mode === "translate" && (!LANG.test(String(b.from)) || !LANG.test(String(b.to)) || b.from === b.to)) {
      throw new Refusal(400, "invalid_input");
    }
    const s = b.section as Record<string, unknown> | undefined;
    if (!s || typeof s !== "object" || typeof s.type !== "string" || !REWRITE_TYPES.includes(s.type) || !(LIBRARY as Record<string, unknown>)[s.type]) {
      throw new Refusal(400, "invalid_input");
    }
    // The member's own section must already be valid (ar + en: the stricter set; the site's languages come later).
    const site = { subdomain: "check", default_lang: "ar", extra_langs: ["en"] };
    const v = validateSite(site, [{ slug: "", kind: "home", title: {}, draft: { v: 1, sections: [s] } }]);
    if (!v.ok) throw new Refusal(400, "invalid_input");
    return { action: "rewrite_section", kind: mode };
  }
  throw new Refusal(400, "invalid_input");
}

type Gen = {
  ok: boolean;
  status: number;
  text: string;
  raw: unknown;
  tokensIn: number;
  tokensOut: number;
  tokensThinking: number | null;
  latencyMs: number;
};

async function generate(key: string, model: string, request: Record<string, unknown>): Promise<Gen> {
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), CALL_TIMEOUT_MS);
  const started = Date.now();
  try {
    const res = await fetch(`${GEMINI}/${model}:generateContent`, {
      method: "POST",
      signal: ctrl.signal,
      headers: { "content-type": "application/json", "x-goog-api-key": key },
      body: JSON.stringify(request),
    });
    const rawText = (await res.text()).split(key).join("[key]");
    let raw: unknown;
    try {
      raw = JSON.parse(rawText);
    } catch {
      raw = { raw_text: rawText.slice(0, 50_000) };
    }
    const p = raw as {
      candidates?: { content?: { parts?: { text?: string; thought?: boolean }[] } }[];
      usageMetadata?: { promptTokenCount?: number; candidatesTokenCount?: number; thoughtsTokenCount?: number };
    };
    const text = (p.candidates?.[0]?.content?.parts ?? []).filter((x) => !x.thought).map((x) => x.text ?? "").join("");
    return {
      ok: res.ok, status: res.status, text, raw, latencyMs: Date.now() - started,
      tokensIn: Number(p.usageMetadata?.promptTokenCount ?? 0), tokensOut: Number(p.usageMetadata?.candidatesTokenCount ?? 0),
      tokensThinking: p.usageMetadata?.thoughtsTokenCount ?? null,
    };
  } catch (e) {
    const aborted = e instanceof DOMException && e.name === "AbortError";
    return { ok: false, status: 0, text: "", raw: { error: aborted ? "timeout" : "network" }, tokensIn: 0, tokensOut: 0, tokensThinking: null, latencyMs: Date.now() - started };
  } finally {
    clearTimeout(timer);
  }
}

// Cold start: load the bundle now (logged: ok with its hash, or unavailable with the reason), so the first AI call does
// not wait and a bad deploy shows in the function's logs without any caller.
siteAi().catch(() => undefined);

import { withCors } from "../_shared/cors.ts";

Deno.serve(withCors(async (req: Request) => {
  try {
    if (req.method !== "POST") return fail(405, "method_not_allowed");
    const url = Deno.env.get("SUPABASE_URL")!;
    const anon = Deno.env.get("SUPABASE_ANON_KEY")!;
    if (!req.headers.get("x-sites-secret") && !req.headers.get("authorization")) return fail(401, "unauthorized");
    if (Number(req.headers.get("content-length") ?? "0") > MAX_BODY) return fail(413, "too_large");
    const rawBody = await req.text();
    if (rawBody.length > MAX_BODY) return fail(413, "too_large");
    let body: Record<string, unknown>;
    try {
      const v = JSON.parse(rawBody);
      if (!v || typeof v !== "object" || Array.isArray(v)) throw new Error();
      body = v;
    } catch {
      return fail(400, "invalid_input");
    }
    const door = await doorFor(req, body, url, anon);
    if (body.action === "quota") return json(200, { quota: await door.rpc("quota", {}) });
    // The AI check and design data (load.ts): before anything is counted, after the caller is known.
    const A = await siteAi().catch(() => {
      throw new Refusal(503, "design_data_unavailable");
    });
    const { AI_EXAMPLES, aiClinicBrief, aiRestyleUser, aiRewriteUser, aiSectionUserV2, aiSystem, aiSystemRestyle, aiSystemV2,
      cleanAiPageV2, cleanAiRestyle, cleanAiSection, cleanAiSectionV2, parseAiJson } = A;
    const { action, kind } = checkInput(A, body);

    const begin = (await door.rpc("begin", { action, kind })) as Begin;
    const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const langs = [begin.site.default_lang, ...(begin.site.extra_langs ?? [])].filter((l) => typeof l === "string" && LANG.test(l));
    const finish = async (outcome: string, g: Gen | null, note: Record<string, unknown>) => {
      const { data } = await admin.rpc("site_ai_finish", {
        p_usage: begin.usage_id, p_outcome: outcome, p_tokens_in: g?.tokensIn ?? 0, p_tokens_out: g?.tokensOut ?? 0, p_note: note,
      });
      return (data as Record<string, number> | null) ?? begin.quota;
    };
    if (action === "rewrite_section" && kind === "translate" && (!langs.includes(String(body.to)) || !langs.includes(String(body.from)))) {
      await finish("error", null, { reason: "language_not_on_site" });
      return fail(400, "invalid_input");
    }
    const { data: key } = await admin.rpc("ai_key");
    if (typeof key !== "string" || key.length < 20) {
      await finish("error", null, { reason: "no_key" });
      return fail(503, "no_key");
    }
    const model = String(begin.model ?? "");
    if (!MODEL.test(model)) {
      await finish("error", null, { reason: "bad_model" });
      return fail(503, "ai_off");
    }

    const section = body.section as { id: string; type: string; version: number; content: Record<string, unknown> } | undefined;
    // spec 025: v2 trees for one section ("build me a section") and for pages; the picture must be one of the site's own.
    const v2 = action === "draft_page";
    const image = typeof body.image === "string" ? body.image : null;
    const restyle = kind === "restyle" || kind === "mobile";
    if (image && v2 && !(Array.isArray(begin.media) ? begin.media : []).includes(image)) {
      await finish("error", null, { reason: "image_not_on_site" });
      return fail(400, "invalid_input");
    }
    const siteData = (begin.data ?? { clinic: { name: {} }, branches: [], doctors: [], services: [] }) as never;
    const clinic = action === "draft_page" ? aiClinicBrief(siteData, langs) : null;
    const theme = (begin.site as { theme?: unknown }).theme;
    const pageKind = kind === "section" ? undefined : kind as "home" | "page" | "landing";
    const userText = restyle
      ? aiRestyleUser({ section: body.section as never, mode: kind === "restyle" ? "style" : "mobile", prompt: String(body.prompt ?? ""), theme })
      : v2
      ? aiSectionUserV2({ langs, prompt: String(body.prompt), data: siteData, image, kind: pageKind, theme,
        imageInfo: image ? (begin.media_info ?? {})[image] ?? null : null,
        examples: pageKind ? (AI_EXAMPLES as Record<string, string>)[pageKind] ?? null : null })
      : aiRewriteUser({ langs, mode: kind as "improve" | "shorten" | "translate", from: body.from as string, to: body.to as string, section: section! });
    const request = {
      systemInstruction: { parts: [{ text: restyle ? aiSystemRestyle(kind === "restyle" ? "style" : "mobile") : v2 ? aiSystemV2(kind === "section" ? "draft_section" : "draft_page") : aiSystem("rewrite_section") }] },
      contents: [{ role: "user", parts: [{ text: userText }] }],
      generationConfig: { temperature: v2 ? 0.6 : restyle ? 0.4 : 0.2, responseMimeType: "application/json", maxOutputTokens: kind === "section" ? 8000 : v2 ? 16000 : 6000 },
    };
    const g = await generate(key, model, request);

    let outcome: string;
    let answer: Response;
    let notes: { path: string; code: string }[] = [];
    if (!g.ok) {
      outcome = g.status === 429 ? "throttled" : g.status === 503 || g.status === 529 ? "overloaded" : "error";
      answer = fail(503, "ai_busy");
    } else {
      const parsed = parseAiJson(g.text);
      if (!parsed) {
        outcome = "bad_json";
        answer = fail(502, "try_again");
      } else if (restyle) {
        const r = cleanAiRestyle(parsed, body.section as never, kind === "restyle" ? "style" : "mobile", langs);
        notes = r.notes;
        outcome = r.ok ? "ok" : "refused";
        answer = r.ok ? json(200, { ok: true, section: r.value, notes: r.notes.slice(0, 40) }) : fail(502, "try_again");
      } else if (action === "draft_page" && kind === "section") {
        const r = cleanAiSectionV2(parsed, langs, image as never);
        notes = r.notes;
        outcome = r.ok ? "ok" : "refused";
        answer = r.ok ? json(200, { ok: true, section: r.value, notes: r.notes.slice(0, 40) }) : fail(502, "try_again");
      } else if (action === "draft_page") {
        const r = cleanAiPageV2(parsed, langs, kind as "home" | "page" | "landing", image as never);
        notes = r.notes;
        outcome = r.ok ? "ok" : "refused";
        answer = r.ok && r.value ? json(200, { ok: true, title: r.value.title, draft: r.value.draft, notes: r.notes.slice(0, 40) }) : fail(502, "try_again");
      } else {
        const r = cleanAiSection(parsed, section!, langs, kind as "improve" | "shorten" | "translate", body.to as string);
        notes = r.notes;
        outcome = r.ok ? "ok" : "refused";
        answer = r.ok ? json(200, { ok: true, section: r.value, notes: r.notes.slice(0, 40) }) : fail(502, "try_again");
      }
    }

    // Count and log; a failure here never changes the answer.
    const codes = [...new Set(notes.map((n) => n.code))];
    const quota = await finish(outcome, g, { notes: notes.length, codes, http: g.status }).catch(() => begin.quota);
    const org = await orgOf(admin, begin.usage_id).catch(() => null);
    if (org) await admin.rpc("ai_usage_add", {
      p_org: org, p_requests: 1, p_conversations: 0,
      p_tokens_in: g.tokensIn, p_tokens_out: g.tokensOut, p_errors: g.ok ? 0 : 1,
    }).then(() => undefined, () => undefined);
    await admin.rpc("ai_call_log", {
      p_call: {
        purpose: action === "draft_page" ? (kind === "section" ? "site_section" : "site_draft") : "site_rewrite",
        subject_kind: "site",
        subject_ids: [begin.site.id],
        org_ids: org ? [org] : [],
        model,
        item_count: 1,
        source: { action, kind, langs, prompt: action === "draft_page" ? String(body.prompt) : null, image, clinic, section_type: section?.type ?? null },
        request,
        response: g.raw,
        http_status: g.status || null,
        outcome: outcome === "ok" ? "ok" : outcome === "refused" ? "refused" : outcome,
        latency_ms: g.latencyMs,
        tokens_in: g.tokensIn,
        tokens_out: g.tokensOut,
        tokens_thinking: g.tokensThinking,
        meta: { usage_id: begin.usage_id, notes: notes.slice(0, 60) },
      },
    }).then(() => undefined, () => undefined);

    const out = await answer.json();
    return json(answer.status, { ...out, quota });
  } catch (e) {
    if (e instanceof Refusal) return fail(e.status, e.code);
    return fail(500, "server_error");
  }
}));

async function orgOf(admin: SupabaseClient, usage: string): Promise<string | null> {
  const { data } = await admin.from("site_ai_usage").select("org_id").eq("id", usage).maybeSingle();
  return (data as { org_id?: string } | null)?.org_id ?? null;
}
