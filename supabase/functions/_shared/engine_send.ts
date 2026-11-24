// The engine's WhatsApp sender (specs/017 server contract "flow-send"), shared by flow-send (cron, all clinics),
// wa-templates test_flow (one clinic, at once) and wa-webhook's instant path (T029).
// Loop until no work or the time budget: claim due wa_auto sends (engine_claim_sends), render each one
// (engine_render runs the send guards of research R13 again), call Meta, and record the result in one transaction
// (engine_send_result). A send whose guards say wait, skip, expire or fall back is routed by _engine_dispatch.
// Tokens come from Vault through wa_token_for and never leave this process; nothing of a message is logged.
import type { SupabaseClient } from "npm:@supabase/supabase-js@2";

const GRAPH = `https://graph.facebook.com/${Deno.env.get("GRAPH_VERSION") ?? "v26.0"}`;

/** At most 20 messages a second per number (Meta's pair rate is far lower per person; this paces the number). */
const MIN_GAP_MS = 50;

export type SendTotals = { sent: number; skipped: number; waiting: number; failed: number };

type Param = { name: string; value: string };
type Rendered = {
  ok: boolean;
  check?: { result?: string; reason?: string };
  send_id: string;
  to: string;
  connection_id: string | null;
  type: "template" | "interactive" | "text";
  template?: { name: string; language: string; body: Param[]; header: Param[] };
  text?: string | null;
  buttons: { index: number; id: string; title: string }[];
};
type Sender = { phoneNumberId: string; token: string };
type Claimed = { id: string };

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

/** The Meta body of one rendered send (named parameters, research R1 and R4; reply buttons carry run:<id>:<choice>). */
export function metaBody(r: Rendered): Record<string, unknown> {
  const base = { messaging_product: "whatsapp", recipient_type: "individual", to: r.to };
  if (r.type === "template" && r.template) {
    const param = (p: Param) => ({ type: "text", parameter_name: p.name, text: p.value });
    const comps: Record<string, unknown>[] = [];
    if (r.template.header.length) comps.push({ type: "header", parameters: r.template.header.map(param) });
    if (r.template.body.length) comps.push({ type: "body", parameters: r.template.body.map(param) });
    for (const b of r.buttons) {
      comps.push({ type: "button", sub_type: "quick_reply", index: String(b.index),
        parameters: [{ type: "payload", payload: b.id }] });
    }
    return { ...base, type: "template",
      template: { name: r.template.name, language: { code: r.template.language },
        ...(comps.length ? { components: comps } : {}) } };
  }
  const text = (r.text ?? "").slice(0, r.type === "interactive" ? 1024 : 4096);
  if (r.type === "interactive" && r.buttons.length) {
    return { ...base, type: "interactive", interactive: { type: "button", body: { text },
      action: { buttons: r.buttons.slice(0, 3).map((b) => ({ type: "reply", reply: { id: b.id, title: b.title } })) } } };
  }
  return { ...base, type: "text", text: { body: text, preview_url: false } };
}

/** Sends the due automatic messages of one clinic ([org]) or of all clinics, until none is left or [budgetMs]. */
export async function runSends(admin: SupabaseClient, opts: { org?: string | null; budgetMs: number }):
  Promise<SendTotals> {
  const totals: SendTotals = { sent: 0, skipped: 0, waiting: 0, failed: 0 };
  const deadline = Date.now() + opts.budgetMs;
  const senders = new Map<string, Sender | null>();
  const lastAt = new Map<string, number>();

  async function senderFor(connectionId: string | null): Promise<Sender | null> {
    if (!connectionId) return null;
    if (!senders.has(connectionId)) {
      const { data } = await admin.rpc("wa_token_for", { p_connection: connectionId });
      const row = Array.isArray(data) ? data[0] : null;
      senders.set(connectionId, row?.token && row?.phone_number_id
        ? { phoneNumberId: String(row.phone_number_id), token: String(row.token) } : null);
    }
    return senders.get(connectionId) ?? null;
  }

  // A send whose guards did not say "go": wait (due_at moves), skip, expire or fall back, by the database.
  async function route(sendId: string) {
    const { data, error } = await admin.rpc("_engine_dispatch", { p_send: sendId, p_phase: "send" });
    const res = error ? "error" : String(data ?? "");
    if (res === "wait" || res === "error") totals.waiting++;
    else if (res === "failed") totals.failed++;
    else if (res === "queued") {
      // The guards passed meanwhile: free the claim so the next round sends it.
      await admin.from("flow_sends").update({ state: "queued", claimed_at: null }).eq("id", sendId).eq("state", "claimed");
      totals.waiting++;
    } else totals.skipped++;
  }

  async function result(sendId: string, provider: string | null, err: string | null) {
    const { data } = await admin.rpc("engine_send_result", { p_send: sendId, p_provider: provider, p_error: err,
      p_pricing: null });
    const res = (data as { result?: string } | null)?.result;
    if (res === "sent") totals.sent++;
    else if (res === "retry") totals.waiting++;
    else if (res === "skipped") totals.skipped++; // Meta's marketing limit or opt-out with no fallback left
    else totals.failed++;
  }

  async function sendOne(sendId: string) {
    const { data: rendered, error } = await admin.rpc("engine_render", { p_send: sendId });
    const r = rendered as Rendered | null;
    if (error || !r) {
      totals.waiting++; // the claim frees itself after 3 minutes
      return;
    }
    if (!r.ok) {
      await route(sendId);
      return;
    }
    const sender = await senderFor(r.connection_id);
    if (!sender) {
      await result(sendId, null, "not_connected");
      return;
    }
    const gap = (lastAt.get(sender.phoneNumberId) ?? 0) + MIN_GAP_MS - Date.now();
    if (gap > 0) await sleep(gap);
    lastAt.set(sender.phoneNumberId, Date.now());
    let res: Response;
    try {
      res = await fetch(`${GRAPH}/${sender.phoneNumberId}/messages`, {
        method: "POST",
        headers: { Authorization: `Bearer ${sender.token}`, "content-type": "application/json" },
        body: JSON.stringify(metaBody(r)),
        signal: AbortSignal.timeout(15000),
      });
    } catch {
      // Meta could not be reached: try again in two minutes (the 24-hour limit still holds at the next check).
      await admin.from("flow_sends").update({ state: "queued", claimed_at: null,
        due_at: new Date(Date.now() + 120000).toISOString(), reason: "network" }).eq("id", sendId);
      totals.waiting++;
      return;
    }
    const payload = await res.json().catch(() => ({})) as {
      messages?: { id?: string }[]; error?: { code?: number };
    };
    const providerId = payload?.messages?.[0]?.id ?? null;
    if (res.ok && providerId) {
      await result(sendId, providerId, null);
      return;
    }
    const code = payload?.error?.code;
    if (code === 190 && r.connection_id) senders.set(r.connection_id, null);
    await result(sendId, null, code ? `meta_${code}` : "send_failed");
  }

  // A send is handled once per call: one that comes back at once (its guards passed meanwhile) waits for the next.
  const handled = new Set<string>();
  while (Date.now() < deadline) {
    const { data, error } = await admin.rpc("engine_claim_sends", { p_org: opts.org ?? null, p_limit: 200 });
    const claimed = (error ? [] : (data ?? [])) as Claimed[];
    if (!claimed.length || claimed.every((s) => handled.has(s.id))) {
      for (const s of claimed) {
        await admin.from("flow_sends").update({ state: "queued", claimed_at: null }).eq("id", s.id).eq("state", "claimed");
      }
      break;
    }
    for (const s of claimed) {
      if (Date.now() >= deadline || handled.has(s.id)) {
        // Out of time, or already handled in this call: give it back at once instead of waiting for the lock.
        await admin.from("flow_sends").update({ state: "queued", claimed_at: null }).eq("id", s.id).eq("state", "claimed");
        continue;
      }
      handled.add(s.id);
      try {
        await sendOne(s.id);
      } catch {
        totals.waiting++;
      }
    }
  }
  return totals;
}

/** One clinic now: its queue and due steps (engine_run_clinic), then its sends. */
export async function runClinic(admin: SupabaseClient, org: string, budgetMs: number): Promise<SendTotals> {
  await admin.rpc("engine_run_clinic", { p_org: org });
  return await runSends(admin, { org, budgetMs });
}
