// wa-send: everything the app asks of a clinic's WhatsApp, as the signed-in member (specs/016 US1).
// Actions: reply (text, or since specs/017 an approved conversation message with reply buttons), resend, media_url,
// test, refresh_health. The token never leaves the server; errors are
// { "code": "<code>" } only. Sending is the one online exception of the offline-first app (constitution II).
import { createClient } from "npm:@supabase/supabase-js@2";

const GRAPH = `https://graph.facebook.com/${Deno.env.get("GRAPH_VERSION") ?? "v26.0"}`;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
const fail = (status: number, code: string) => json(status, { code });

type Client = ReturnType<typeof createClient>;
type Ctx = { caller: Client; admin: Client; body: Record<string, unknown>; userId: string };

Deno.serve(async (req: Request) => {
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
      case "reply":
        return await reply(ctx, String(body.conversation_id ?? ""), String(body.client_id ?? ""), body.text,
          body.template_id);
      case "resend":
        return await resend(ctx);
      case "media_url":
        return await media(ctx);
      case "test":
        return await testSend(ctx);
      case "refresh_health":
        return await refreshHealth(ctx);
      default:
        return fail(400, "invalid_input");
    }
  } catch (_) {
    return fail(500, "server_error");
  }
});

// The member of the caller in [org] holding [permission], or null.
async function memberWith(caller: Client, org: string, permission: string): Promise<string | null> {
  const { data: allowed } = await caller.rpc("has_permission", { p_org_id: org, p_key: permission });
  if (allowed !== true) return null;
  const { data: member } = await caller.rpc("my_member_id", { p_org_id: org });
  return typeof member === "string" ? member : null;
}

async function tokenFor(admin: Client, connectionId: string | null) {
  if (!connectionId) return null;
  const { data } = await admin.rpc("wa_token_for", { p_connection: connectionId });
  const row = Array.isArray(data) ? data[0] : null;
  return row && row.token ? (row as { phone_number_id: string; token: string }) : null;
}

function metaCode(payload: unknown): string {
  const code = (payload as { error?: { code?: number } })?.error?.code;
  if (code === 131047) return "window_closed";
  if (code === 131026) return "no_whatsapp";
  if (code === 131050) return "opted_out";
  if (code === 190) return "token_expired";
  if (code === 130429 || code === 131056) return "rate_limited";
  return code ? `meta_${code}` : "send_failed";
}

type Session = { id: string; header_text: string | null; footer: string | null; variable_fallbacks: Record<string, string>;
  buttons: { type?: string; text?: string; key?: string }[] };

// An approved conversation message (specs/017 R5) of the clinic, with at most three reply buttons.
async function sessionTemplate(ctx: Ctx, org: string, id: unknown): Promise<Session | null | "invalid"> {
  if (id == null) return null;
  if (typeof id !== "string" || !UUID.test(id)) return "invalid";
  const { data } = await ctx.caller.from("message_templates")
    .select("id, org_id, kind, status, header_text, footer, buttons, variable_fallbacks")
    .eq("id", id).is("deleted_at", null).maybeSingle();
  if (!data || data.org_id !== org || data.kind !== "session" || data.status === "archived") return "invalid";
  const buttons = ((data.buttons ?? []) as Session["buttons"]).filter((b) => (b.type ?? "quick_reply") === "quick_reply");
  if (buttons.length < 1 || buttons.length > 3) return "invalid";
  return { ...(data as unknown as Session), buttons };
}

// A header or footer of a conversation message: its variables take their fallback texts.
const fill = (text: string | null, fallbacks: Record<string, string>) =>
  (text ?? "").replace(/\{\{([a-z_]+)\}\}/g, (_, k: string) => fallbacks?.[k] ?? "").trim();

async function reply(ctx: Ctx, conversationId: string, clientId: string, text: unknown, templateId?: unknown) {
  if (!UUID.test(conversationId) || !UUID.test(clientId) || typeof text !== "string") return fail(400, "invalid_input");
  const body = text.trim();
  if (body.length < 1 || body.length > 4096) return fail(400, "invalid_input");
  // Read through the caller: RLS shows only conversations of their clinic.
  const { data: conv } = await ctx.caller.from("conversations").select("id, org_id").eq("id", conversationId).maybeSingle();
  if (!conv) return fail(404, "not_found");
  const member = await memberWith(ctx.caller, conv.org_id as string, "inbox.reply");
  if (!member) return fail(403, "not_allowed");
  const session = await sessionTemplate(ctx, conv.org_id as string, templateId);
  if (session === "invalid" || (session && body.length > 1024)) return fail(400, "invalid_input");

  const { data: out, error } = await ctx.admin.rpc("wa_outbound", {
    p_member: member, p_conversation: conversationId, p_id: clientId, p_text: body,
  });
  if (error) {
    const code = /^[a-z_]+/.exec(error.message ?? "")?.[0] ?? "server_error";
    return fail(code === "window_closed" || code === "do_not_message" ? 409 : 400, code);
  }
  // The same client id twice: already sent, nothing more to do.
  if (out.state !== "queued") return json(200, { id: clientId, state: out.state });
  if (session) {
    await ctx.admin.from("messages").update({ kind: "interactive", template_id: session.id })
      .eq("id", clientId).eq("state", "queued");
  }

  const tok = await tokenFor(ctx.admin, out.connection_id as string | null);
  if (!tok) {
    await ctx.admin.rpc("wa_outbound_result", { p_id: clientId, p_provider: null, p_error: "not_connected" });
    return fail(409, "not_connected");
  }
  const res = await fetch(`${GRAPH}/${tok.phone_number_id}/messages`, {
    method: "POST",
    headers: { Authorization: `Bearer ${tok.token}`, "content-type": "application/json" },
    body: JSON.stringify({
      messaging_product: "whatsapp", recipient_type: "individual",
      // A person known only by their WhatsApp username has a business-scoped user id instead of a phone.
      ...(out.to ? { to: out.to } : { recipient: out.recipient }),
      ...(session ? { type: "interactive", interactive: interactive(session, clientId, body) }
        : { type: "text", text: { preview_url: false, body } }),
    }),
  });
  const payload = await res.json().catch(() => ({}));
  const providerId = (payload as { messages?: { id?: string }[] })?.messages?.[0]?.id ?? null;
  if (!res.ok || !providerId) {
    const code = metaCode(payload);
    await ctx.admin.rpc("wa_outbound_result", { p_id: clientId, p_provider: null, p_error: code });
    if (code === "token_expired") {
      // The console and Settings › Messages show the connection as broken until the team renews the token.
      await ctx.admin.from("channel_connections").update({ status: "broken", broken_reason: "token_expired" })
        .eq("id", out.connection_id as string);
    }
    return fail(code === "window_closed" ? 409 : 502, code);
  }
  await ctx.admin.rpc("wa_outbound_result", { p_id: clientId, p_provider: providerId, p_error: null });
  return json(200, { id: clientId, state: "sent" });
}

// Reply buttons (research R5): the id carries msg:<message id>:<choice key> so the answer is known; titles <= 20.
function interactive(s: Session, clientId: string, body: string) {
  const header = fill(s.header_text, s.variable_fallbacks).slice(0, 60);
  const footer = fill(s.footer, s.variable_fallbacks).slice(0, 60);
  return {
    type: "button",
    ...(header ? { header: { type: "text", text: header } } : {}),
    body: { text: body },
    ...(footer ? { footer: { text: footer } } : {}),
    action: {
      buttons: s.buttons.map((b, i) => ({
        type: "reply",
        reply: { id: `msg:${clientId}:${b.key || i}`.slice(0, 256), title: (b.text ?? "").slice(0, 20) },
      })),
    },
  };
}

// A failed message sent again as a new message with the device's new client id; the failed one stays.
async function resend(ctx: Ctx) {
  const messageId = String(ctx.body.message_id ?? "");
  if (!UUID.test(messageId)) return fail(400, "invalid_input");
  const { data: msg } = await ctx.caller.from("messages").select("conversation_id, body, state, direction, kind, template_id")
    .eq("id", messageId).maybeSingle();
  if (!msg) return fail(404, "not_found");
  if (msg.state !== "failed" || msg.direction !== "out") return fail(409, "not_failed");
  if (msg.kind === "template") return fail(409, "use_template_send");
  return await reply(ctx, msg.conversation_id as string, String(ctx.body.client_id ?? ""), msg.body,
    msg.kind === "interactive" ? msg.template_id : undefined);
}

// Streams a photo, voice note, video or document from Meta; nothing is stored. Meta keeps media 7 days.
async function media(ctx: Ctx) {
  const messageId = String(ctx.body.message_id ?? "");
  if (!UUID.test(messageId)) return fail(400, "invalid_input");
  const { data: msg } = await ctx.caller.from("messages").select("org_id, conversation_id, media_id, media_mime")
    .eq("id", messageId).maybeSingle();
  if (!msg || !msg.media_id) return fail(404, "not_found");
  if (!(await memberWith(ctx.caller, msg.org_id as string, "inbox.view"))) return fail(403, "not_allowed");
  const { data: conv } = await ctx.admin.from("conversations").select("connection_id").eq("id", msg.conversation_id).maybeSingle();
  const tok = await tokenFor(ctx.admin, (conv?.connection_id as string) ?? null);
  if (!tok) return fail(409, "not_connected");
  const meta = await fetch(`${GRAPH}/${msg.media_id}`, { headers: { Authorization: `Bearer ${tok.token}` } });
  if (!meta.ok) return fail(410, "gone");
  const info = await meta.json() as { url?: string; mime_type?: string; file_size?: number };
  if (!info.url) return fail(410, "gone");
  const file = await fetch(info.url, { headers: { Authorization: `Bearer ${tok.token}` } });
  if (!file.ok || !file.body) return fail(410, "gone");
  return new Response(file.body, {
    status: 200,
    headers: {
      "content-type": info.mime_type ?? (msg.media_mime as string) ?? "application/octet-stream",
      ...(info.file_size ? { "content-length": String(info.file_size) } : {}),
      "cache-control": "no-store",
    },
  });
}

// The Synapse team member of a clinic, with that clinic's connection.
async function teamConnection(ctx: Ctx) {
  const orgId = String(ctx.body.org_id ?? "");
  if (!UUID.test(orgId)) return { error: fail(400, "invalid_input") };
  const { data: member } = await ctx.caller.rpc("my_member_id", { p_org_id: orgId });
  if (typeof member !== "string") return { error: fail(403, "not_allowed") };
  const { data: m } = await ctx.admin.from("members").select("is_system").eq("id", member).maybeSingle();
  if (m?.is_system !== true) return { error: fail(403, "not_allowed") };
  const { data: conn } = await ctx.admin.from("channel_connections").select("id")
    .eq("org_id", orgId).is("deleted_at", null).maybeSingle();
  const tok = await tokenFor(ctx.admin, (conn?.id as string) ?? null);
  if (!conn || !tok) return { error: fail(409, "not_connected") };
  return { orgId, connectionId: conn.id as string, tok };
}

// Sends Meta's ready "hello_world" template (allowed outside the reply window) to a number the team types.
async function testSend(ctx: Ctx) {
  const t = await teamConnection(ctx);
  if ("error" in t) return t.error;
  const to = String(ctx.body.to ?? "").replace(/\D/g, "");
  if (to.length < 8 || to.length > 15) return fail(400, "invalid_input");
  const res = await fetch(`${GRAPH}/${t.tok.phone_number_id}/messages`, {
    method: "POST",
    headers: { Authorization: `Bearer ${t.tok.token}`, "content-type": "application/json" },
    body: JSON.stringify({
      messaging_product: "whatsapp", to, type: "template",
      template: { name: "hello_world", language: { code: "en_US" } },
    }),
  });
  const payload = await res.json().catch(() => ({}));
  if (!res.ok) return fail(502, metaCode(payload));
  await ctx.admin.from("platform_audit").insert({ admin_id: ctx.userId, action: "whatsapp_test_sent", org_id: t.orgId, detail: {} })
    .then(() => {}, () => {});
  return json(200, { ok: true });
}

// Reads the number's quality, status and limit from Meta into the connection row.
async function refreshHealth(ctx: Ctx) {
  const t = await teamConnection(ctx);
  if ("error" in t) return t.error;
  const res = await fetch(
    `${GRAPH}/${t.tok.phone_number_id}?fields=quality_rating,status,name_status,messaging_limit_tier,display_phone_number`,
    { headers: { Authorization: `Bearer ${t.tok.token}` } },
  );
  const info = await res.json().catch(() => ({})) as Record<string, string | undefined>;
  if (!res.ok) {
    const code = metaCode(info);
    if (code === "token_expired") {
      await ctx.admin.from("channel_connections").update({ status: "broken", broken_reason: "token_expired", checked_at: new Date().toISOString() })
        .eq("id", t.connectionId);
    }
    return fail(502, code);
  }
  const update = {
    quality: info.quality_rating ?? null,
    messaging_limit: info.messaging_limit_tier ?? null,
    display_phone: info.display_phone_number ?? undefined,
    checked_at: new Date().toISOString(),
  };
  await ctx.admin.from("channel_connections").update(update).eq("id", t.connectionId);
  return json(200, { quality: update.quality, status: info.status ?? null, name_status: info.name_status ?? null,
    messaging_limit: update.messaging_limit });
}
