// wa-templates: a clinic's WhatsApp message templates at Meta, as the signed-in member (specs/017 US2, T015).
// Actions: submit, refresh, delete (automation.manage / automation.view), send_template (inbox.reply: the Inbox's
// template send when the reply window is closed, FR-023), test_flow (automation.manage: a test run of a flow on the
// clinic's test numbers, T024).
// Tokens come from Vault through wa_token_for and never leave the server; errors are { "code": "<code>" } only.
// Meta names are <key>_v<version> (research R2); parameters are named (R1, R4).
import { createClient } from "npm:@supabase/supabase-js@2";
import { runClinic } from "../_shared/engine_send.ts";

const GRAPH = `https://graph.facebook.com/${Deno.env.get("GRAPH_VERSION") ?? "v26.0"}`;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const VARIABLE = /\{\{([a-z_]+)\}\}/g;

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
const fail = (status: number, code: string) => json(status, { code });

type Client = ReturnType<typeof createClient>;
type Ctx = { caller: Client; admin: Client; body: Record<string, unknown>; userId: string };
type Template = {
  id: string; org_id: string; key: string; version: number; kind: string; category: string | null;
  language: string; header_text: string | null; body: string; footer: string | null;
  buttons: { type?: string; text?: string; key?: string; url?: string; phone?: string }[];
  variable_fallbacks: Record<string, string>; status: string; meta_template_id: string | null;
  deleted_at: string | null;
};
type Wa = { connectionId: string; wabaId: string; phoneNumberId: string; token: string };

import { withCors } from "../_shared/cors.ts";

Deno.serve(withCors(async (req: Request) => {
  try {
    if (req.method !== "POST") return fail(405, "method_not_allowed");
    const url = Deno.env.get("SUPABASE_URL")!;
    const caller = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: u, error: ue } = await caller.auth.getUser();
    if (ue || !u.user) return fail(401, "not_allowed");
    let body: Record<string, unknown>;
    try {
      body = await req.json();
    } catch {
      return fail(400, "invalid_input");
    }
    const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const ctx: Ctx = { caller, admin, body, userId: u.user.id };
    switch (body.action) {
      case "submit":
        return await submit(ctx);
      case "refresh":
        return await refresh(ctx);
      case "delete":
        return await remove(ctx);
      case "send_template":
        return await sendTemplate(ctx);
      case "test_flow":
        return await testFlow(ctx);
      default:
        return fail(400, "invalid_input");
    }
  } catch (_) {
    return fail(500, "server_error");
  }
}));

// The member of the caller in [org] holding [permission] (the Synapse team member holds every key), or null.
async function memberWith(caller: Client, org: string, permission: string): Promise<string | null> {
  const { data: allowed } = await caller.rpc("has_permission", { p_org_id: org, p_key: permission });
  if (allowed !== true) return null;
  const { data: member } = await caller.rpc("my_member_id", { p_org_id: org });
  return typeof member === "string" ? member : null;
}

// The clinic's WhatsApp account: its WABA id, number and token (from Vault), or null when not connected.
async function waFor(admin: Client, org: string): Promise<Wa | null> {
  const { data: conn } = await admin.from("channel_connections").select("id, business_id")
    .eq("org_id", org).eq("channel", "whatsapp").is("deleted_at", null).maybeSingle();
  if (!conn?.id || !conn.business_id) return null;
  const { data } = await admin.rpc("wa_token_for", { p_connection: conn.id });
  const row = Array.isArray(data) ? data[0] : null;
  if (!row?.token || !row.phone_number_id) return null;
  return { connectionId: conn.id as string, wabaId: conn.business_id as string, phoneNumberId: row.phone_number_id,
    token: row.token };
}

// A Meta error as a code. 190 also marks the connection broken, as 016's wa-send does.
async function metaError(admin: Client, wa: Wa, payload: unknown): Promise<string> {
  const err = (payload as { error?: { code?: number; error_subcode?: number } })?.error;
  if (err?.code === 190) {
    await admin.from("channel_connections").update({ status: "broken", broken_reason: "token_expired" })
      .eq("id", wa.connectionId);
    return "token_expired";
  }
  return err?.code ? `meta_${err.code}` : "send_failed";
}

async function graph(wa: Wa, path: string, init: RequestInit = {}) {
  const res = await fetch(`${GRAPH}/${path}`, {
    ...init,
    headers: { Authorization: `Bearer ${wa.token}`, "content-type": "application/json", ...(init.headers ?? {}) },
  });
  const payload = await res.json().catch(() => ({}));
  return { ok: res.ok, payload: payload as Record<string, unknown> };
}

// A database error message as its code ("not_allowed", "do_not_message"…).
const dbCode = (e: { message?: string } | null) => /^[a-z_]+/.exec(e?.message ?? "")?.[0] ?? "server_error";

async function templateRow(ctx: Ctx, id: unknown): Promise<Template | null> {
  if (typeof id !== "string" || !UUID.test(id)) return null;
  // Read through the caller: RLS shows only templates of their clinics.
  const { data } = await ctx.caller.from("message_templates").select("*").eq("id", id).is("deleted_at", null)
    .maybeSingle();
  return (data as Template | null) ?? null;
}

const metaName = (t: Template) => `${t.key}_v${t.version}`;

const variablesIn = (text: string | null) => [...new Set([...(text ?? "").matchAll(VARIABLE)].map((m) => m[1]))];

// Examples Meta's reviewers see for each variable (R1), from the template's fallbacks, else neutral samples.
const SAMPLES: Record<string, [string, string]> = {
  patient_name: ["Ahmed Ali", "أحمد علي"], first_name: ["Ahmed", "أحمد"], clinic_name: ["Smile Clinic", "عيادة الابتسامة"],
  clinic_phone: ["+201000000000", "+201000000000"], branch_name: ["Nasr City", "مدينة نصر"],
  branch_map_link: ["https://maps.google.com/?q=clinic", "https://maps.google.com/?q=clinic"],
  doctor_name: ["Dr. Sara", "د. سارة"], appointment_date: ["12/01/2027", "12/01/2027"],
  appointment_time: ["10:30", "10:30"], service_name: ["Check-up", "كشف"], booking_code: ["1042", "1042"],
};
function example(t: Template, name: string): string {
  const fallback = t.variable_fallbacks?.[name];
  if (fallback && fallback.trim()) return fallback.trim();
  const s = SAMPLES[name];
  return s ? (t.language.startsWith("ar") ? s[1] : s[0]) : name;
}

// Meta's template body (R1): HEADER (text), BODY, FOOTER, BUTTONS, named parameters with examples.
function components(t: Template): Record<string, unknown>[] {
  const out: Record<string, unknown>[] = [];
  const named = (text: string | null) => variablesIn(text).map((n) => ({ param_name: n, example: example(t, n) }));
  if (t.header_text?.trim()) {
    const h = named(t.header_text);
    out.push({ type: "HEADER", format: "TEXT", text: t.header_text,
      ...(h.length ? { example: { header_text_named_params: h } } : {}) });
  }
  const b = named(t.body);
  out.push({ type: "BODY", text: t.body, ...(b.length ? { example: { body_text_named_params: b } } : {}) });
  if (t.footer?.trim()) out.push({ type: "FOOTER", text: t.footer });
  const buttons = (t.buttons ?? []).map((x) => {
    if (x.type === "url") return { type: "URL", text: x.text, url: x.url };
    if (x.type === "phone") return { type: "PHONE_NUMBER", text: x.text, phone_number: x.phone };
    return { type: "QUICK_REPLY", text: x.text };
  });
  if (buttons.length) out.push({ type: "BUTTONS", buttons });
  return out;
}

const STATUS: Record<string, string> = {
  APPROVED: "approved", REINSTATED: "approved", REJECTED: "rejected", PENDING: "submitted", IN_APPEAL: "submitted",
  PAUSED: "paused", DISABLED: "disabled", ARCHIVED: "archived", PENDING_DELETION: "archived", DELETED: "archived",
};

// Meta's view of one template stored through wa_template_status (an approved v<n+1> archives v<n> there).
async function store(admin: Client, templateId: string, meta: Record<string, unknown>) {
  const status = STATUS[String(meta.status ?? "").toUpperCase()] ?? null;
  const reason = typeof meta.rejected_reason === "string" && meta.rejected_reason !== "NONE"
    ? meta.rejected_reason : null;
  await admin.rpc("wa_template_status", {
    p_template: templateId, p_status: status, p_reason: reason,
    p_category: typeof meta.category === "string" ? meta.category : null,
    p_quality: (meta.quality_score as { score?: string } | undefined)?.score ?? null,
    p_meta_id: meta.id != null ? String(meta.id) : null,
  });
}

// submit: a draft or rejected template goes to Meta for review. A rejected one Meta already knows is edited
// (POST /<template id>), which sends it back to review under the same name.
async function submit(ctx: Ctx) {
  const t = await templateRow(ctx, ctx.body.template_id);
  if (!t) return fail(404, "not_found");
  const member = await memberWith(ctx.caller, t.org_id, "automation.manage");
  if (!member) return fail(403, "not_allowed");
  if (t.kind !== "template" || !t.category || !["draft", "rejected"].includes(t.status) || !t.body.trim()) {
    return fail(409, "invalid_input");
  }
  const wa = await waFor(ctx.admin, t.org_id);
  if (!wa) return fail(409, "not_connected");
  const comps = components(t);
  const category = t.category.toUpperCase();
  let r = t.meta_template_id
    ? await graph(wa, t.meta_template_id, { method: "POST", body: JSON.stringify({ category, components: comps }) })
    : await graph(wa, `${wa.wabaId}/message_templates`, {
      method: "POST",
      body: JSON.stringify({ name: metaName(t), language: t.language, category, parameter_format: "named",
        components: comps }),
    });
  let metaId = t.meta_template_id ?? (r.payload.id != null ? String(r.payload.id) : null);
  if (!r.ok) {
    // The name already exists in this language (an earlier submit whose answer was lost): adopt Meta's template.
    const sub = (r.payload as { error?: { error_subcode?: number } }).error?.error_subcode;
    const found = sub === 2388024 ? await findByName(wa, t) : null;
    if (!found) return fail(502, await metaError(ctx.admin, wa, r.payload));
    r = { ok: true, payload: found };
    metaId = String(found.id);
  }
  await ctx.admin.from("message_templates").update({
    status: "submitted", status_reason: null, status_at: new Date().toISOString(), meta_template_id: metaId,
    submitted_by: member, submitted_at: new Date().toISOString(), updated_at: new Date().toISOString(),
  }).eq("id", t.id);
  // Meta may decide at once (APPROVED, or a different category); store what it answered.
  if (metaId && (r.payload.status || r.payload.category)) await store(ctx.admin, t.id, { ...r.payload, id: metaId });
  const { data: now } = await ctx.admin.from("message_templates").select("status, category").eq("id", t.id)
    .maybeSingle();
  return json(200, { status: now?.status ?? "submitted", category: now?.category ?? t.category });
}

const FIELDS = "id,name,language,status,category,quality_score,rejected_reason";

async function findByName(wa: Wa, t: Template): Promise<Record<string, unknown> | null> {
  const r = await graph(wa, `${wa.wabaId}/message_templates?name=${encodeURIComponent(metaName(t))}&fields=${FIELDS}`);
  const rows = (r.payload.data as Record<string, unknown>[] | undefined) ?? [];
  return rows.find((x) => x.name === metaName(t) && x.language === t.language) ?? null;
}

// refresh: Meta's status, category and quality of one template, or of every submitted template of a clinic (for a
// clinic whose app is not subscribed to the template fields yet, research R3).
async function refresh(ctx: Ctx) {
  if (ctx.body.template_id != null) {
    const t = await templateRow(ctx, ctx.body.template_id);
    if (!t) return fail(404, "not_found");
    if (!(await memberWith(ctx.caller, t.org_id, "automation.view"))) return fail(403, "not_allowed");
    if (t.kind !== "template" || t.status === "draft") return json(200, { updated: 0 });
    const wa = await waFor(ctx.admin, t.org_id);
    if (!wa) return fail(409, "not_connected");
    const found = t.meta_template_id
      ? (await graph(wa, `${t.meta_template_id}?fields=${FIELDS}`))
      : { ok: true, payload: (await findByName(wa, t)) ?? {} };
    if (!found.ok) return fail(502, await metaError(ctx.admin, wa, found.payload));
    if (found.payload.id == null) return json(200, { updated: 0 });
    await store(ctx.admin, t.id, found.payload);
    return json(200, { updated: 1 });
  }
  const org = String(ctx.body.org_id ?? "");
  if (!UUID.test(org)) return fail(400, "invalid_input");
  if (!(await memberWith(ctx.caller, org, "automation.view"))) return fail(403, "not_allowed");
  const wa = await waFor(ctx.admin, org);
  if (!wa) return fail(409, "not_connected");
  const { data: ours } = await ctx.admin.from("message_templates")
    .select("id, key, version, language, meta_template_id")
    .eq("org_id", org).eq("kind", "template").is("deleted_at", null).neq("status", "draft");
  const rows = (ours ?? []) as Pick<Template, "id" | "key" | "version" | "language" | "meta_template_id">[];
  if (!rows.length) return json(200, { updated: 0 });
  let next: string | null = `${wa.wabaId}/message_templates?fields=${FIELDS}&limit=100`;
  let updated = 0;
  for (let page = 0; next && page < 30; page++) {
    const r = await graph(wa, next);
    if (!r.ok) return fail(502, await metaError(ctx.admin, wa, r.payload));
    for (const m of (r.payload.data as Record<string, unknown>[] | undefined) ?? []) {
      const mine = rows.find((x) => x.meta_template_id === String(m.id)) ??
        rows.find((x) => !x.meta_template_id && `${x.key}_v${x.version}` === m.name && x.language === m.language);
      if (mine) {
        await store(ctx.admin, mine.id, m);
        updated++;
      }
    }
    const after = (r.payload.paging as { cursors?: { after?: string }; next?: string } | undefined);
    next = after?.next && after.cursors?.after
      ? `${wa.wabaId}/message_templates?fields=${FIELDS}&limit=100&after=${encodeURIComponent(after.cursors.after)}`
      : null;
  }
  return json(200, { updated });
}

// delete: a draft only here; a template Meta knows is deleted there first (by name and id, so other languages stay).
async function remove(ctx: Ctx) {
  const t = await templateRow(ctx, ctx.body.template_id);
  if (!t) return fail(404, "not_found");
  if (!(await memberWith(ctx.caller, t.org_id, "automation.manage"))) return fail(403, "not_allowed");
  // A template an active flow's live version sends cannot go (merge_row says the same for archiving).
  const { data: steps } = await ctx.admin.from("flow_steps").select("version_id")
    .or(`template_id.eq.${t.id},session_template_id.eq.${t.id}`).is("deleted_at", null).limit(500);
  const versions = [...new Set(((steps ?? []) as { version_id: string }[]).map((s) => s.version_id))];
  const { count } = versions.length
    ? await ctx.admin.from("flows").select("id", { count: "exact", head: true }).eq("state", "active")
      .is("deleted_at", null).in("current_version_id", versions)
    : { count: 0 };
  const active = (count ?? 0) > 0;
  if (active) return fail(409, "in_use");
  if (t.kind === "template" && t.meta_template_id) {
    const wa = await waFor(ctx.admin, t.org_id);
    if (!wa) return fail(409, "not_connected");
    const r = await graph(wa,
      `${wa.wabaId}/message_templates?name=${encodeURIComponent(metaName(t))}&hsm_id=${encodeURIComponent(t.meta_template_id)}`,
      { method: "DELETE" });
    // 100 with "does not exist": Meta has already forgotten it.
    const code = (r.payload as { error?: { code?: number } }).error?.code;
    if (!r.ok && code !== 100) return fail(502, await metaError(ctx.admin, wa, r.payload));
  }
  const now = new Date().toISOString();
  await ctx.admin.from("message_templates").update({
    deleted_at: now, updated_at: now, ...(t.status === "draft" ? {} : { status: "archived", status_at: now }),
  }).eq("id", t.id);
  return json(200, { ok: true });
}

// send_template: the Inbox's template send (FR-023) with the values the member saw and edited.
async function sendTemplate(ctx: Ctx) {
  const conversationId = String(ctx.body.conversation_id ?? "");
  const clientId = String(ctx.body.client_id ?? "");
  const templateId = String(ctx.body.template_id ?? "");
  const values = ctx.body.values ?? {};
  if (!UUID.test(conversationId) || !UUID.test(clientId) || !UUID.test(templateId) ||
    typeof values !== "object" || Array.isArray(values)) return fail(400, "invalid_input");
  const { data: conv } = await ctx.caller.from("conversations").select("id, org_id").eq("id", conversationId)
    .maybeSingle();
  if (!conv) return fail(404, "not_found");
  const member = await memberWith(ctx.caller, conv.org_id as string, "inbox.reply");
  if (!member) return fail(403, "not_allowed");

  const { data: out, error } = await ctx.admin.rpc("wa_template_outbound", {
    p_member: member, p_conversation: conversationId, p_id: clientId, p_template: templateId, p_values: values,
  });
  if (error) {
    const code = dbCode(error);
    return fail(["do_not_message", "opted_out", "marketing_limit", "not_ready"].includes(code) ? 409 : 400, code);
  }
  // The same client id twice: already sent, nothing more to do.
  if (out.state !== "queued") return json(200, { id: clientId, state: out.state });
  const wa = await waFor(ctx.admin, conv.org_id as string);
  if (!wa) {
    await ctx.admin.rpc("wa_template_result", { p_id: clientId, p_provider: null, p_error: "not_connected" });
    return fail(409, "not_connected");
  }
  const tpl = out.template as {
    name: string; language: string; header: { name: string; value: string }[];
    body: { name: string; value: string }[]; buttons: { index: number; payload: string }[];
  };
  const param = (p: { name: string; value: string }) => ({ type: "text", parameter_name: p.name, text: p.value });
  const comps: Record<string, unknown>[] = [];
  if (tpl.header.length) comps.push({ type: "header", parameters: tpl.header.map(param) });
  if (tpl.body.length) comps.push({ type: "body", parameters: tpl.body.map(param) });
  for (const b of tpl.buttons) {
    comps.push({ type: "button", sub_type: "quick_reply", index: String(b.index),
      parameters: [{ type: "payload", payload: b.payload }] });
  }
  const r = await graph(wa, `${wa.phoneNumberId}/messages`, {
    method: "POST",
    body: JSON.stringify({
      messaging_product: "whatsapp", recipient_type: "individual",
      ...(out.to ? { to: out.to } : { recipient: out.recipient }), type: "template",
      template: { name: tpl.name, language: { code: tpl.language }, ...(comps.length ? { components: comps } : {}) },
    }),
  });
  const providerId = (r.payload as { messages?: { id?: string }[] })?.messages?.[0]?.id ?? null;
  if (!r.ok || !providerId) {
    const metaCode = (r.payload as { error?: { code?: number } }).error?.code;
    const code = await metaError(ctx.admin, wa, r.payload);
    await ctx.admin.rpc("wa_template_result", { p_id: clientId, p_provider: null,
      p_error: metaCode ? `meta_${metaCode}` : code });
    return fail(502, code);
  }
  await ctx.admin.rpc("wa_template_result", { p_id: clientId, p_provider: providerId, p_error: null });
  return json(200, { id: clientId, state: "sent" });
}

// test_flow (T024, R16, decision 5): a test run of a version of the flow on a real person's details, sent only to the
// clinic's test numbers, with one-minute waits and "would do" lines instead of tags, stages, tasks and scores. The run
// starts at once and its first messages leave before the answer; growth_tick sends the rest.
async function testFlow(ctx: Ctx) {
  const flowId = String(ctx.body.flow_id ?? "");
  const versionId = String(ctx.body.version_id ?? "");
  const contactId = String(ctx.body.contact_id ?? "");
  if (!UUID.test(flowId) || !UUID.test(versionId) || !UUID.test(contactId)) return fail(400, "invalid_input");
  const { data: flow } = await ctx.caller.from("flows").select("id, org_id").eq("id", flowId).maybeSingle();
  if (!flow) return fail(404, "not_found");
  const member = await memberWith(ctx.caller, flow.org_id as string, "automation.manage");
  if (!member) return fail(403, "not_allowed");
  const { data: settings } = await ctx.admin.from("messaging_settings").select("test_numbers")
    .eq("org_id", flow.org_id).maybeSingle();
  const numbers = String(settings?.test_numbers ?? "").split(",").map((x) => x.trim()).filter((x) => x);
  if (!numbers.length) return fail(409, "no_test_number");
  const { data: started, error } = await ctx.admin.rpc("engine_test_flow", {
    p_member: member, p_flow: flowId, p_version: versionId, p_contact: contactId,
  });
  if (error) {
    const code = dbCode(error);
    return fail(code === "no_test_number" ? 409 : code === "not_found" ? 404 : 400, code);
  }
  const runId = String((started as { run_id?: string } | null)?.run_id ?? "");
  try {
    await runClinic(ctx.admin, flow.org_id as string, 15_000);
  } catch {
    // The run has started; growth_tick sends what is left within the minute.
  }
  return json(200, { run_id: runId, to: numbers[0] });
}
