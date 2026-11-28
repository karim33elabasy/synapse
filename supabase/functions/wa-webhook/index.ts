// wa-webhook: Meta's address for one clinic's WhatsApp (specs/016 US1, research R1–R4). One path per clinic:
// /functions/v1/wa-webhook/<clinic_key>. GET answers Meta's verification with that clinic's verify token.
// POST checks X-Hub-Signature-256 (HMAC-SHA256 of the raw bytes with the clinic's app secret) and hands the
// notice to the database function wa_ingest, which does all the work. It answers 200 for every signed notice,
// so Meta never retries what was already stored. Deployed with --no-verify-jwt (Meta sends no JWT).
// The instant path (specs/017 research R6, T029): when wa_ingest says the clinic's engine has work due now (a rule
// listens to what arrived, or a run waits for this reply), the clinic's queue and runs are processed and its due
// automatic messages sent after Meta has its 200, in EdgeRuntime.waitUntil. Nothing there can change the answer.
// Messenger and Instagram (same Meta app, same app secret and verify token): a body with `object: "page"` or
// `object: "instagram"` goes to meta_ingest instead; the profile name of a new sender is read once, after the 200.
import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";
import { runClinic } from "../_shared/engine_send.ts";

const MAX_BYTES = 3 * 1024 * 1024;
const KEY = /^[0-9a-f]{36}$/;
/** Background work stays well inside the function's wall clock (150 s on the free plan) after the answer. */
const INSTANT_BUDGET_MS = 60_000;
const GRAPH = `https://graph.facebook.com/${Deno.env.get("GRAPH_VERSION") ?? "v26.0"}`;

type Ingest = { org_id?: string | null; engine_due?: boolean | null };
declare const EdgeRuntime: { waitUntil(p: Promise<unknown>): void } | undefined;

/** Runs [org]'s engine after the response; any failure is swallowed (the minute tick picks the work up). */
function afterAnswer(admin: SupabaseClient, ingest: Ingest | null) {
  const org = ingest?.engine_due === true ? ingest.org_id : null;
  if (!org) return;
  const work = runClinic(admin, org, INSTANT_BUDGET_MS).catch(() => undefined);
  try {
    if (typeof EdgeRuntime !== "undefined") EdgeRuntime.waitUntil(work);
  } catch (_) {
    // No background runtime: the work still runs while the isolate lives; the tick is the safety net.
  }
}

type NewProfile = { identity_id: string; psid: string; channel: string; connection_id: string };

/** Reads each new Messenger/Instagram sender's name once with the Page token; a refusal leaves the placeholder. */
async function fetchProfiles(admin: SupabaseClient, list: NewProfile[]) {
  for (const p of list.slice(0, 10)) {
    if (!/^[0-9]{3,64}$/.test(p.psid)) continue;
    const { data } = await admin.rpc("wa_token_for", { p_connection: p.connection_id });
    const token = (Array.isArray(data) ? data[0] : null)?.token as string | undefined;
    if (!token) continue;
    const fields = p.channel === "instagram" ? "name,username" : "name,first_name,last_name";
    const res = await fetch(`${GRAPH}/${p.psid}?fields=${fields}`, { headers: { Authorization: `Bearer ${token}` } })
      .catch(() => null);
    if (!res || !res.ok) continue;
    const info = await res.json().catch(() => ({})) as { name?: string; username?: string; first_name?: string;
      last_name?: string };
    const name = info.name ?? ([info.first_name, info.last_name].filter(Boolean).join(" ") || info.username);
    if (name) await admin.rpc("meta_set_profile", { p_identity: p.identity_id, p_name: name });
  }
}

function inBackground(work: Promise<unknown>) {
  try {
    if (typeof EdgeRuntime !== "undefined") EdgeRuntime.waitUntil(work);
  } catch (_) {
    // No background runtime: the work still runs while the isolate lives.
  }
}

type Connection = { connection_id: string; org_id: string; app_secret: string; verify_token: string };

function clinicKey(url: URL): string | null {
  const parts = url.pathname.split("/").filter((p) => p.length > 0);
  const key = parts[parts.length - 1] ?? "";
  return KEY.test(key) ? key : null;
}

function hexToBytes(hex: string): Uint8Array | null {
  if (!/^[0-9a-f]+$/i.test(hex) || hex.length % 2 !== 0) return null;
  const out = new Uint8Array(hex.length / 2);
  for (let i = 0; i < out.length; i++) out[i] = parseInt(hex.substr(i * 2, 2), 16);
  return out;
}

async function signatureOk(secret: string, raw: Uint8Array, header: string | null): Promise<boolean> {
  if (!header || !header.startsWith("sha256=")) return false;
  const sig = hexToBytes(header.slice(7));
  if (!sig) return false;
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" },
    false, ["verify"]);
  return await crypto.subtle.verify("HMAC", key, sig, raw);
}

Deno.serve(async (req: Request) => {
  try {
    const url = new URL(req.url);
    const key = clinicKey(url);
    if (!key) return new Response("not found", { status: 404 });
    const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data, error } = await admin.rpc("wa_connection_for_key", { p_key: key });
    if (error) return new Response("error", { status: 500 });
    const conn = (Array.isArray(data) ? data[0] : null) as Connection | null;
    if (!conn) return new Response("not found", { status: 404 });

    if (req.method === "GET") {
      const mode = url.searchParams.get("hub.mode");
      const token = url.searchParams.get("hub.verify_token");
      const challenge = url.searchParams.get("hub.challenge") ?? "";
      if (mode === "subscribe" && token === conn.verify_token && challenge.length <= 200) {
        return new Response(challenge, { status: 200, headers: { "content-type": "text/plain" } });
      }
      return new Response("forbidden", { status: 403 });
    }
    if (req.method !== "POST") return new Response("method not allowed", { status: 405 });

    const length = Number(req.headers.get("content-length") ?? "0");
    if (length > MAX_BYTES) return new Response("too large", { status: 413 });
    const raw = new Uint8Array(await req.arrayBuffer());
    if (raw.byteLength > MAX_BYTES) return new Response("too large", { status: 413 });

    const ok = await signatureOk(conn.app_secret, raw, req.headers.get("x-hub-signature-256"));
    await admin.rpc("wa_signature_result", { p_connection: conn.connection_id, p_ok: ok });
    if (!ok) return new Response("bad signature", { status: 401 });

    let body: unknown;
    try {
      body = JSON.parse(new TextDecoder().decode(raw));
    } catch {
      return new Response("ok", { status: 200 });
    }
    const object = (body as { object?: unknown })?.object;
    if (object === "page" || object === "instagram") {
      const { data: meta } = await admin.rpc("meta_ingest", { p_connection: conn.connection_id, p_body: body });
      const list = ((meta as { new_profiles?: NewProfile[] } | null)?.new_profiles ?? []);
      if (list.length > 0) inBackground(fetchProfiles(admin, list).catch(() => undefined));
      return new Response("ok", { status: 200 });
    }
    // wa_ingest stores, deduplicates and logs; whatever it answers, Meta gets 200.
    const { data: ingest } = await admin.rpc("wa_ingest", { p_connection: conn.connection_id, p_body: body });
    try {
      afterAnswer(admin, ingest as Ingest | null);
    } catch (_) {
      // The instant path never changes Meta's answer.
    }
    return new Response("ok", { status: 200 });
  } catch (_) {
    return new Response("error", { status: 500 });
  }
});
