// flow-send: sends the engine's due automatic WhatsApp messages (specs/017 server contract, T020).
// Called by growth_tick through pg_net (body {} for all clinics) and, with { "org_id": … }, for one clinic.
// No user session: the header x-engine-secret must equal the Vault secret engine_secret (engine_secret_ok, read with
// the service role). Deployed with verify_jwt = false. Answers { sent, skipped, waiting, failed }; errors are codes.
import { createClient } from "npm:@supabase/supabase-js@2";
import { runClinic, runSends } from "../_shared/engine_send.ts";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
/** The contract's 120 seconds, less a margin for the last Meta call and the answer. */
const BUDGET_MS = 110_000;

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
const fail = (status: number, code: string) => json(status, { code });

Deno.serve(async (req: Request) => {
  try {
    if (req.method !== "POST") return fail(405, "method_not_allowed");
    const secret = req.headers.get("x-engine-secret") ?? "";
    if (secret.length < 32) return fail(401, "not_allowed");
    const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: ok } = await admin.rpc("engine_secret_ok", { p_secret: secret });
    if (ok !== true) return fail(401, "not_allowed");
    let body: Record<string, unknown> = {};
    try {
      body = await req.json();
    } catch {
      body = {};
    }
    const org = body?.org_id;
    if (org != null && (typeof org !== "string" || !UUID.test(org))) return fail(400, "invalid_input");
    const totals = typeof org === "string"
      ? await runClinic(admin, org, BUDGET_MS)
      : await runSends(admin, { org: null, budgetMs: BUDGET_MS });
    return json(200, totals);
  } catch (_) {
    return fail(500, "server_error");
  }
});
