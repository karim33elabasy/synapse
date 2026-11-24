// ai-rate: rates waiting conversations with Gemini (specs/017 US8, server contract "ai-rate", research R22–R27).
// Two entries, deployed with verify_jwt = false (growth_tick's _engine_call sends no Authorization header):
//   * growth_tick (header x-engine-secret = Vault engine_secret, checked with engine_secret_ok): every clinic whose
//     day has ended, one batch after another, until no work, no budget or 110 s.
//   * the app (a member's session, body { "action": "rate_now", "conversation_id" | "org_id" }): engine_rate_now
//     checks inbox.view and the clinic's daily limit and puts the conversation(s) first, then that clinic's Rate now
//     queue runs at once; the answer comes when done, or 202 { "code": "still_running" } after 50 s while the rest
//     finishes in the background.
// Per batch: ai_claim_batch (claimed 5 minutes, the budget and the clinic's share checked there) → cleaned text
// (ai_batch.ts) → one generateContent call paced at ai_settings.rpm → each result checked here and again in SQL
// (ai_save_rating) → ai_usage_add. HTTP 429, or two failures in a row → ai_pause (until the next midnight Pacific,
// one platform_audit row for the Synapse team) and the claims are freed. The key comes from Vault (ai_key, service
// role) and is sent in a header, never in the URL; no key answers { "state": "no_key" } and does nothing. Nothing of
// a conversation or of Gemini's answer is logged or stored beyond the rating columns; errors are codes only.
import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";
import {
  type CallResult,
  type ClaimedItem,
  cleanItems,
  rateBatch,
  responseSchema,
  type Service,
  systemInstruction,
  userText,
} from "../_shared/ai_batch.ts";

const GEMINI = "https://generativelanguage.googleapis.com/v1beta/models";
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const MODEL = /^[a-z0-9][a-z0-9.\-]{2,79}$/;
/** The contract's 120 seconds, less a margin for the last call and the answer. */
const CRON_BUDGET_MS = 110_000;
/** Rate now answers within this; the rest goes on in the background. */
const RATE_NOW_WAIT_MS = 50_000;
const CALL_TIMEOUT_MS = 45_000;

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
const fail = (status: number, code: string) => json(status, { code });

type Totals = { batches: number; rated: number; back: number; state: string };
type Claim = {
  state: string;
  org_id?: string;
  model?: string;
  rpm?: number;
  items?: ClaimedItem[];
  services?: Service[];
  names?: string[];
};

declare const EdgeRuntime: { waitUntil(p: Promise<unknown>): void } | undefined;

Deno.serve(async (req: Request) => {
  try {
    if (req.method !== "POST") return fail(405, "method_not_allowed");
    const url = Deno.env.get("SUPABASE_URL")!;
    const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    let body: Record<string, unknown> = {};
    try {
      body = await req.json();
    } catch {
      body = {};
    }

    const secret = req.headers.get("x-engine-secret");
    if (secret !== null) {
      if (secret.length < 32) return fail(401, "not_allowed");
      const { data: ok } = await admin.rpc("engine_secret_ok", { p_secret: secret });
      if (ok !== true) return fail(401, "not_allowed");
      const key = await aiKey(admin);
      if (!key) return json(200, { state: "no_key" });
      return json(200, await run(admin, key, { org: null, rateNow: false, budgetMs: CRON_BUDGET_MS }));
    }

    // From the app: the member's own session.
    const caller = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: u, error: ue } = await caller.auth.getUser();
    if (ue || !u.user) return fail(401, "not_allowed");
    if (body.action !== "rate_now") return fail(400, "invalid_input");
    const conv = body.conversation_id;
    const org = body.org_id;
    if ((conv != null && (typeof conv !== "string" || !UUID.test(conv))) ||
      (org != null && (typeof org !== "string" || !UUID.test(org))) || (conv == null && org == null)) {
      return fail(400, "invalid_input");
    }
    const key = await aiKey(admin);
    if (!key) return fail(409, "no_key");
    const { data: queued, error } = await caller.rpc("engine_rate_now", {
      p_org: typeof org === "string" ? org : null,
      p_conversation: typeof conv === "string" ? conv : null,
    });
    if (error) {
      const code = ["not_allowed", "ai_off", "limit_reached", "nothing_to_rate"].find((c) => error.message?.includes(c));
      return fail(code === "not_allowed" ? 403 : code ? 409 : 500, code ?? "server_error");
    }
    const clinic = String((queued as { org_id?: string })?.org_id ?? org ?? "");
    if (!UUID.test(clinic)) return fail(500, "server_error");
    const work = run(admin, key, { org: clinic, rateNow: true, budgetMs: CRON_BUDGET_MS });
    const timer = new Promise<null>((r) => setTimeout(() => r(null), RATE_NOW_WAIT_MS));
    const done = await Promise.race([work, timer]);
    if (done === null) {
      if (typeof EdgeRuntime !== "undefined") EdgeRuntime.waitUntil(work.catch(() => undefined));
      return json(202, { code: "still_running", queued: (queued as { queued?: number })?.queued ?? 0 });
    }
    return json(200, { ...done, queued: (queued as { queued?: number })?.queued ?? 0 });
  } catch (_) {
    return fail(500, "server_error");
  }
});

async function aiKey(admin: SupabaseClient): Promise<string | null> {
  const { data, error } = await admin.rpc("ai_key");
  return !error && typeof data === "string" && data.length >= 20 ? data : null;
}

/** Batches until no work, no budget, a pause or the time budget. */
async function run(admin: SupabaseClient, key: string, opts: { org: string | null; rateNow: boolean; budgetMs: number }):
  Promise<Totals> {
  const totals: Totals = { batches: 0, rated: 0, back: 0, state: "empty" };
  const deadline = Date.now() + opts.budgetMs;
  let lastCallAt = 0;
  let failuresInRow = 0;

  while (Date.now() < deadline - CALL_TIMEOUT_MS / 2) {
    const { data, error } = await admin.rpc("ai_claim_batch", { p_org: opts.org, p_rate_now: opts.rateNow });
    if (error || !data) {
      totals.state = "error";
      break;
    }
    const claim = data as Claim;
    totals.state = claim.state;
    if (claim.state !== "ok" || !claim.items?.length || !claim.org_id) break;
    const model = String(claim.model ?? "");
    const items = claim.items;
    const byLabel = new Map(items.map((i) => [i.label, i]));
    if (!MODEL.test(model)) {
      await admin.rpc("ai_release", { p_conversations: items.map((i) => i.conversation_id) });
      totals.state = "bad_model";
      break;
    }
    const services = claim.services ?? [];
    const gapMs = Math.ceil(60_000 / Math.max(1, Number(claim.rpm ?? 8)));

    const call = async (part: ReturnType<typeof cleanItems>): Promise<CallResult> => {
      const wait = lastCallAt + gapMs - Date.now();
      if (wait > 0) await new Promise((r) => setTimeout(r, wait));
      lastCallAt = Date.now();
      return await generate(key, model, services, part);
    };
    const outcome = await rateBatch(cleanItems(items, claim.names ?? []), services, call);
    totals.batches++;

    let saved = 0;
    const back = new Set(outcome.back);
    for (const [label, rating] of outcome.ok) {
      const it = byLabel.get(label);
      if (!it) continue;
      const { data: res } = await admin.rpc("ai_save_rating", {
        p_conversation: it.conversation_id,
        p_upto: it.upto_at,
        p_result: rating,
        p_model: model,
      });
      if (res === "saved") saved++;
      else if (res !== "stale" && res !== "gone") back.add(label);
    }
    const backIds = [...back].map((l) => byLabel.get(l)?.conversation_id).filter((x): x is string => !!x);
    if (backIds.length) await admin.rpc("ai_release", { p_conversations: backIds });
    await admin.rpc("ai_usage_add", {
      p_org: claim.org_id,
      p_requests: outcome.requests,
      p_conversations: saved,
      p_tokens_in: outcome.tokensIn,
      p_tokens_out: outcome.tokensOut,
      p_errors: outcome.errors,
    });
    totals.rated += saved;
    totals.back += backIds.length;

    if (outcome.failedStatus !== undefined) {
      failuresInRow++;
      if (outcome.failedStatus === 429 || failuresInRow >= 2) {
        await admin.rpc("ai_pause", { p_reason: outcome.failedStatus === 429 ? "http_429" : "service_failed" });
        totals.state = "paused";
        break;
      }
    } else {
      failuresInRow = 0;
    }
  }
  return totals;
}

/** One generateContent call (R23). The key goes in a header; the answer is returned, never logged. */
async function generate(key: string, model: string, services: Service[],
  items: ReturnType<typeof cleanItems>): Promise<CallResult> {
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), CALL_TIMEOUT_MS);
  try {
    const res = await fetch(`${GEMINI}/${model}:generateContent`, {
      method: "POST",
      signal: ctrl.signal,
      headers: { "content-type": "application/json", "x-goog-api-key": key },
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: systemInstruction(services) }] },
        contents: [{ role: "user", parts: [{ text: userText(items) }] }],
        generationConfig: {
          temperature: 0,
          responseMimeType: "application/json",
          responseJsonSchema: responseSchema(items.map((i) => i.id), services),
        },
      }),
    });
    if (!res.ok) {
      await res.body?.cancel();
      return { ok: false, status: res.status };
    }
    const payload = await res.json() as {
      candidates?: { content?: { parts?: { text?: string }[] } }[];
      usageMetadata?: { promptTokenCount?: number; candidatesTokenCount?: number };
    };
    const text = (payload.candidates?.[0]?.content?.parts ?? []).map((p) => p.text ?? "").join("");
    return {
      ok: true,
      text,
      tokensIn: Number(payload.usageMetadata?.promptTokenCount ?? 0),
      tokensOut: Number(payload.usageMetadata?.candidatesTokenCount ?? 0),
    };
  } catch {
    return { ok: false, status: 0 };
  } finally {
    clearTimeout(timer);
  }
}
