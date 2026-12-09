// meta-webhook (specs/028 US1 + US6): the ONE webhook address of BondX's Meta app for every clinic.
//   GET  /meta-webhook                 Meta's verification (hub.verify_token = Vault meta_verify_token).
//   POST /meta-webhook                 events: X-Hub-Signature-256 checked with the app secret on the raw bytes, then
//                                      routed by asset id to the clinic (_shared/meta_ingest.ts). Always 200 once signed.
//   POST /meta-webhook/deauth          Meta's deauthorize callback (signed_request).
//   POST /meta-webhook/data-deletion   Meta's data deletion callback (signed_request) -> { url, confirmation_code }.
//   POST with x-engine-secret {action:"replay"}  replays kept events that are due (minute tick).
// Deployed with verify_jwt = false (Meta sends no JWT). The per-clinic wa-webhook of spec 016 keeps working.
import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";
import { runClinic } from "../_shared/engine_send.ts";
import { ingestBody, type NewProfile, replayDue } from "../_shared/meta_ingest.ts";
import { parseSignedRequest, signatureOk } from "../_shared/meta_platform.ts";

const MAX_BYTES = 3 * 1024 * 1024;
const INSTANT_BUDGET_MS = 60_000;

declare const EdgeRuntime: { waitUntil(p: Promise<unknown>): void } | undefined;

function inBackground(work: Promise<unknown>) {
  try {
    if (typeof EdgeRuntime !== "undefined") EdgeRuntime.waitUntil(work.catch(() => undefined));
  } catch (_) {
    // No background runtime: the work still runs while the isolate lives; the tick is the safety net.
  }
}

type Cfg = { app_secret: string | null; verify_token: string; graph_version: string };

async function config(admin: SupabaseClient): Promise<Cfg> {
  const { data } = await admin.rpc("meta_app_config");
  const c = (data ?? {}) as Cfg;
  return {
    app_secret: Deno.env.get("META_APP_SECRET") || c.app_secret,
    verify_token: Deno.env.get("META_VERIFY_TOKEN") || c.verify_token,
    graph_version: c.graph_version || "v26.0",
  };
}

async function fetchProfiles(admin: SupabaseClient, graphVersion: string, list: NewProfile[]) {
  for (const p of list.slice(0, 10)) {
    if (!/^[0-9]{3,64}$/.test(p.psid)) continue;
    const { data } = await admin.rpc("wa_token_for", { p_connection: p.connection_id });
    const token = (Array.isArray(data) ? data[0] : null)?.token as string | undefined;
    if (!token) continue;
    const fields = p.channel === "instagram" ? "name,username" : "name,first_name,last_name";
    const res = await fetch(`https://graph.facebook.com/${graphVersion}/${p.psid}?fields=${fields}`, {
      headers: { Authorization: `Bearer ${token}` },
    }).catch(() => null);
    if (!res || !res.ok) continue;
    const info = await res.json().catch(() => ({})) as { name?: string; username?: string; first_name?: string;
      last_name?: string };
    const name = info.name ?? ([info.first_name, info.last_name].filter(Boolean).join(" ") || info.username);
    if (name) await admin.rpc("meta_set_profile", { p_identity: p.identity_id, p_name: name });
  }
}

const text = (status: number, body: string) => new Response(body, { status, headers: { "content-type": "text/plain" } });

Deno.serve(async (req: Request) => {
  try {
    const url = new URL(req.url);
    const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const tail = url.pathname.split("/").filter(Boolean).pop() ?? "";

    if (req.method === "GET") {
      const cfg = await config(admin);
      const mode = url.searchParams.get("hub.mode");
      const token = url.searchParams.get("hub.verify_token");
      const challenge = url.searchParams.get("hub.challenge") ?? "";
      if (mode === "subscribe" && token && token === cfg.verify_token && challenge.length <= 200) {
        return text(200, challenge);
      }
      return text(403, "forbidden");
    }
    if (req.method !== "POST") return text(405, "method not allowed");

    const engine = req.headers.get("x-engine-secret");
    if (engine !== null) {
      if (engine.length < 32) return text(401, "not allowed");
      const { data: ok } = await admin.rpc("engine_secret_ok", { p_secret: engine });
      if (ok !== true) return text(401, "not allowed");
      const n = await replayDue(admin, 30);
      return new Response(JSON.stringify({ replayed: n }), { headers: { "content-type": "application/json" } });
    }

    const length = Number(req.headers.get("content-length") ?? "0");
    if (length > MAX_BYTES) return text(413, "too large");
    const raw = new Uint8Array(await req.arrayBuffer());
    if (raw.byteLength > MAX_BYTES) return text(413, "too large");
    const cfg = await config(admin);
    if (!cfg.app_secret) return text(503, "not configured");

    if (tail === "deauth" || tail === "data-deletion") {
      const form = new URLSearchParams(new TextDecoder().decode(raw));
      const signed = await parseSignedRequest(form.get("signed_request") ?? "", cfg.app_secret);
      if (!signed?.user_id) return text(400, "bad request");
      const kind = tail === "deauth" ? "deauthorize" : "data_deletion";
      const { data: code } = await admin.rpc("meta_data_request", { p_kind: kind, p_user: String(signed.user_id) });
      if (kind === "deauthorize") return text(200, "ok");
      const status = `https://app.bondxtech.com/meta/deletion.html?code=${encodeURIComponent(String(code ?? ""))}`;
      return new Response(JSON.stringify({ url: status, confirmation_code: code }), {
        headers: { "content-type": "application/json" },
      });
    }

    if (!(await signatureOk(cfg.app_secret, raw, req.headers.get("x-hub-signature-256")))) {
      return text(401, "bad signature");
    }
    let body: unknown;
    try {
      body = JSON.parse(new TextDecoder().decode(raw));
    } catch {
      return text(200, "ok");
    }
    const res = await ingestBody(admin, body, false);
    for (const org of res.engineOrgs) inBackground(runClinic(admin, org, INSTANT_BUDGET_MS));
    if (res.profiles.length > 0) inBackground(fetchProfiles(admin, cfg.graph_version, res.profiles));
    return text(200, "ok");
  } catch (_) {
    return text(500, "error");
  }
});
