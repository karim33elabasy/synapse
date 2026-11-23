// wa-webhook: Meta's address for one clinic's WhatsApp (specs/016 US1, research R1–R4). One path per clinic:
// /functions/v1/wa-webhook/<clinic_key>. GET answers Meta's verification with that clinic's verify token.
// POST checks X-Hub-Signature-256 (HMAC-SHA256 of the raw bytes with the clinic's app secret) and hands the
// notice to the database function wa_ingest, which does all the work. It answers 200 for every signed notice,
// so Meta never retries what was already stored. Deployed with --no-verify-jwt (Meta sends no JWT).
import { createClient } from "npm:@supabase/supabase-js@2";

const MAX_BYTES = 3 * 1024 * 1024;
const KEY = /^[0-9a-f]{36}$/;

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
    // wa_ingest stores, deduplicates and logs; whatever it answers, Meta gets 200.
    await admin.rpc("wa_ingest", { p_connection: conn.connection_id, p_body: body });
    return new Response("ok", { status: 200 });
  } catch (_) {
    return new Response("error", { status: 500 });
  }
});
