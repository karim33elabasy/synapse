// wa-send: everything the app asks of a clinic's WhatsApp, as the signed-in member (specs/016 US1).
// Actions: reply (text, or since specs/017 an approved conversation message with reply buttons), resend, media_url,
// test, refresh_health, and meta_connect (Settings › Messages, settings.clinic: subscribes the app to the clinic's
// Facebook Page and records the Page and its Instagram account). A reply in a Messenger or Instagram conversation
// goes through the Send API with the Page token (Vault). The token never leaves the server; errors are
// { "code": "<code>" } only. Sending is the one online exception of the offline-first app (constitution II).
import { createClient } from "npm:@supabase/supabase-js@2";
import { readHealth } from "../_shared/wa_health.ts";

const GRAPH = `https://graph.facebook.com/${Deno.env.get("GRAPH_VERSION") ?? "v26.0"}`;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
const fail = (status: number, code: string) => json(status, { code });

type Client = ReturnType<typeof createClient>;
type Ctx = { caller: Client; admin: Client; body: Record<string, unknown>; userId: string };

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
      case "reply":
        return await reply(ctx, String(body.conversation_id ?? ""), String(body.client_id ?? ""), body.text,
          body.template_id);
      case "resend":
        return await resend(ctx);
      case "media_send":
        return await mediaSend(ctx);
      case "media_url":
        return await media(ctx);
      case "test":
        return await testSend(ctx);
      case "refresh_health":
        return await refreshHealth(ctx);
      case "meta_connect":
        return await metaConnect(ctx);
      default:
        return fail(400, "invalid_input");
    }
  } catch (_) {
    return fail(500, "server_error");
  }
}));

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

  const { data: link } = await ctx.admin.from("channel_connections").select("channel, page_id, human_agent_tag")
    .eq("id", out.connection_id as string).maybeSingle();
  if (link && link.channel !== "whatsapp") {
    return await metaReply(ctx, conv.org_id as string, conversationId, clientId, body, session, out, link as MetaLink);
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

// A photo, voice note, video or document a member attaches (specs/028 round 2). The app sends the bytes (already
// compressed, <= 5 MB) as base64; WhatsApp: uploaded to the number then sent by id; Messenger: sent as a file in the
// Send API. Instagram takes media by public URL only, so it is refused. Same rules as a text reply: window, consent.
const MEDIA_KINDS: Record<string, string[]> = {
  image: ["image/jpeg", "image/png", "image/webp"],
  video: ["video/mp4"],
  audio: ["audio/ogg", "audio/mpeg", "audio/mp4", "audio/aac"],
  document: ["application/pdf"],
};
async function mediaSend(ctx: Ctx) {
  const conversationId = String(ctx.body.conversation_id ?? "");
  const clientId = String(ctx.body.client_id ?? "");
  const kind = String(ctx.body.kind ?? "");
  const mime = String(ctx.body.mime ?? "");
  const data = ctx.body.data_base64;
  const caption = typeof ctx.body.caption === "string" ? (ctx.body.caption as string).slice(0, 1024) : "";
  const name = String(ctx.body.filename ?? "file").replace(/[^A-Za-z0-9._-]/g, "_").slice(0, 80) || "file";
  if (!UUID.test(conversationId) || !UUID.test(clientId) || !(MEDIA_KINDS[kind] ?? []).includes(mime) ||
    typeof data !== "string" || data.length < 4 || data.length > 7_200_000) return fail(400, "invalid_input");
  const { data: conv } = await ctx.caller.from("conversations").select("id, org_id").eq("id", conversationId).maybeSingle();
  if (!conv) return fail(404, "not_found");
  const member = await memberWith(ctx.caller, conv.org_id as string, "inbox.reply");
  if (!member) return fail(403, "not_allowed");
  let bytes: Uint8Array;
  try {
    bytes = Uint8Array.from(atob(data), (c) => c.charCodeAt(0));
  } catch {
    return fail(400, "invalid_input");
  }
  if (bytes.length > 5_242_880) return fail(413, "too_large");
  const { data: out, error } = await ctx.admin.rpc("inbox_media_begin", {
    p_member: member, p_conversation: conversationId, p_id: clientId, p_kind: kind, p_mime: mime, p_caption: caption,
  });
  if (error) {
    const code = /^[a-z_]+/.exec(error.message ?? "")?.[0] ?? "server_error";
    return fail(code === "window_closed" || code === "do_not_message" ? 409 : 400, code);
  }
  if (out.state !== "queued") return json(200, { id: clientId, state: out.state });
  const failWith = async (code: string, status: number) => {
    await ctx.admin.rpc("wa_outbound_result", { p_id: clientId, p_provider: null, p_error: code });
    return fail(status, code);
  };
  const { data: link } = await ctx.admin.from("channel_connections").select("channel, page_id, human_agent_tag")
    .eq("id", out.connection_id as string).maybeSingle();
  const blob = new Blob([bytes], { type: mime });
  if (link && link.channel !== "whatsapp") {
    if (link.channel !== "messenger") return await failWith("media_channel", 400);
    const recipient = (out.recipient ?? out.to) as string | null;
    const token = await pageToken(ctx.admin, conv.org_id as string, out.connection_id as string, (link as MetaLink).page_id, false);
    if (!recipient || !token) return await failWith("not_connected", 409);
    const form = new FormData();
    form.set("recipient", JSON.stringify({ id: recipient }));
    form.set("messaging_type", "RESPONSE");
    form.set("message", JSON.stringify({ attachment: { type: kind === "document" ? "file" : kind, payload: { is_reusable: false } } }));
    form.set("filedata", blob, name);
    const res = await fetch(`${GRAPH}/me/messages`, { method: "POST", headers: { Authorization: `Bearer ${token}` }, body: form });
    const payload = await res.json().catch(() => ({}));
    const providerId = (payload as { message_id?: string })?.message_id ?? null;
    if (!res.ok || !providerId) {
      const code = metaSendCode(payload);
      return await failWith(code, code === "window_closed" ? 409 : 502);
    }
    await ctx.admin.rpc("wa_outbound_result", { p_id: clientId, p_provider: providerId, p_error: null });
    return json(200, { id: clientId, state: "sent" });
  }
  const tok = await tokenFor(ctx.admin, out.connection_id as string | null);
  if (!tok) return await failWith("not_connected", 409);
  const form = new FormData();
  form.set("messaging_product", "whatsapp");
  form.set("type", mime);
  form.set("file", blob, name);
  const up = await fetch(`${GRAPH}/${tok.phone_number_id}/media`, { method: "POST", headers: { Authorization: `Bearer ${tok.token}` }, body: form });
  const upPayload = await up.json().catch(() => ({}));
  const mediaId = (upPayload as { id?: string })?.id ?? null;
  if (!up.ok || !mediaId) return await failWith(metaCode(upPayload), 502);
  await ctx.admin.rpc("inbox_media_sent", { p_id: clientId, p_media: mediaId });
  const media: Record<string, unknown> = { id: mediaId };
  if (caption && (kind === "image" || kind === "video" || kind === "document")) media.caption = caption;
  if (kind === "document") media.filename = name;
  const res = await fetch(`${GRAPH}/${tok.phone_number_id}/messages`, {
    method: "POST",
    headers: { Authorization: `Bearer ${tok.token}`, "content-type": "application/json" },
    body: JSON.stringify({
      messaging_product: "whatsapp", recipient_type: "individual",
      ...(out.to ? { to: out.to } : { recipient: out.recipient }), type: kind, [kind]: media,
    }),
  });
  const payload = await res.json().catch(() => ({}));
  const providerId = (payload as { messages?: { id?: string }[] })?.messages?.[0]?.id ?? null;
  if (!res.ok || !providerId) {
    const code = metaCode(payload);
    if (code === "token_expired") {
      await ctx.admin.from("channel_connections").update({ status: "broken", broken_reason: "token_expired" })
        .eq("id", out.connection_id as string);
    }
    return await failWith(code, code === "window_closed" ? 409 : 502);
  }
  await ctx.admin.rpc("wa_outbound_result", { p_id: clientId, p_provider: providerId, p_error: null });
  return json(200, { id: clientId, state: "sent" });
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
  if (/^https:\/\//.test(msg.media_id as string)) return await metaMedia(msg.media_id as string, msg.media_mime as string | null);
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
    .eq("org_id", orgId).eq("channel", "whatsapp").is("deleted_at", null).maybeSingle();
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

// Reads the number's quality, status and limit from Meta into the connection row, through the shared reader of
// specs/019 (R16) and wa_health_save (a reading with source `team`); the answer to the console is unchanged.
async function refreshHealth(ctx: Ctx) {
  const t = await teamConnection(ctx);
  if ("error" in t) return t.error;
  const reading = await readHealth(fetch, Deno.env.get("GRAPH_VERSION") ?? "v26.0", t.tok.phone_number_id, t.tok.token);
  const { data: saved, error } = await ctx.admin.rpc("wa_health_save", {
    p_connection: t.connectionId,
    p_reading: { ...reading, source: "team" },
  });
  if ("code" in reading) return fail(502, reading.code);
  if (error) return fail(500, "server_error");
  const s = (saved ?? {}) as Record<string, string | null>;
  return json(200, { quality: s.quality ?? null, status: reading.status, name_status: reading.name_status,
    messaging_limit: s.messaging_limit ?? reading.limit_tier });
}

// ---- Messenger and Instagram (same Meta app as WhatsApp; the Page token is derived from the clinic's stored
// system-user token of specs/018 and kept in Vault) ----

type MetaLink = { channel: string; page_id: string | null; human_agent_tag: boolean | null };
type GraphError = { error?: { code?: number; error_subcode?: number; message?: string } };

function metaSendCode(payload: unknown): string {
  const e = (payload as GraphError)?.error;
  if (!e) return "send_failed";
  if (e.code === 10 && e.error_subcode === 2018278) return "window_closed";
  if (e.code === 10 || e.code === 200 || e.code === 230) return "meta_permission";
  if (e.code === 551) return "no_whatsapp";
  if (e.code === 190) return "token_expired";
  if (e.code === 4 || e.code === 613 || e.code === 32) return "rate_limited";
  return e.code ? `meta_${e.code}` : "send_failed";
}

/** The Page token: the cached one (Vault), or a fresh one read from the system-user token and cached. */
async function pageToken(admin: Client, org: string, connectionId: string, pageId: string | null, fresh: boolean) {
  if (!fresh) {
    const tok = await tokenFor(admin, connectionId);
    if (tok?.token) return tok.token;
  }
  if (!pageId) return null;
  // The never-expiring Page token the team stored (messenger_page_token:<org>:<page>), when there is one.
  const { data: stored } = await admin.rpc("meta_stored_page_token", { p_org: org, p_page: pageId });
  if (typeof stored === "string" && stored.length >= 20) {
    await admin.rpc("meta_page_token_put", { p_org: org, p_token: stored });
    return stored;
  }
  const { data } = await admin.rpc("ads_token_for", { p_org: org });
  const system = (Array.isArray(data) ? data[0] : null)?.token as string | undefined;
  if (!system) return null;
  const res = await fetch(`${GRAPH}/${pageId}?fields=access_token`, { headers: { Authorization: `Bearer ${system}` } });
  const info = await res.json().catch(() => ({})) as { access_token?: string };
  if (!res.ok || !info.access_token) return null;
  await admin.rpc("meta_page_token_put", { p_org: org, p_token: info.access_token });
  return info.access_token;
}

async function metaReply(ctx: Ctx, org: string, conversationId: string, clientId: string, body: string,
  session: Session | null, out: Record<string, unknown>, link: MetaLink) {
  const connectionId = out.connection_id as string;
  const recipient = (out.recipient ?? out.to) as string | null;
  if (!recipient) {
    await ctx.admin.rpc("wa_outbound_result", { p_id: clientId, p_provider: null, p_error: "send_failed" });
    return fail(400, "send_failed");
  }
  // Past the standard 24 hours only when the clinic allowed the HUMAN_AGENT tag (the window is then 7 days).
  const { data: cv } = await ctx.admin.from("conversations").select("identity_id").eq("id", conversationId).maybeSingle();
  const { data: who } = await ctx.admin.from("channel_identities").select("last_inbound_at")
    .eq("id", (cv?.identity_id as string) ?? "").maybeSingle();
  const last = who?.last_inbound_at ? Date.parse(who.last_inbound_at as string) : 0;
  const tagged = link.human_agent_tag === true && Date.now() - last > 24 * 3600 * 1000;
  const message: Record<string, unknown> = { text: body };
  if (session) {
    message.quick_replies = session.buttons.map((b, i) => ({
      content_type: "text", title: (b.text ?? "").slice(0, 20), payload: `msg:${clientId}:${b.key || i}`.slice(0, 1000),
    }));
  }
  const payloadOut = JSON.stringify({
    recipient: { id: recipient },
    messaging_type: tagged ? "MESSAGE_TAG" : "RESPONSE",
    ...(tagged ? { tag: "HUMAN_AGENT" } : {}),
    message,
  });
  let token = await pageToken(ctx.admin, org, connectionId, link.page_id, false);
  let res: Response | null = null;
  let payload: unknown = {};
  for (let attempt = 0; attempt < 2 && token; attempt++) {
    res = await fetch(`${GRAPH}/me/messages`, {
      method: "POST",
      headers: { Authorization: `Bearer ${token}`, "content-type": "application/json" },
      body: payloadOut,
    });
    payload = await res.json().catch(() => ({}));
    if (res.ok || metaSendCode(payload) !== "token_expired") break;
    token = await pageToken(ctx.admin, org, connectionId, link.page_id, true);
  }
  if (!token) {
    await ctx.admin.rpc("wa_outbound_result", { p_id: clientId, p_provider: null, p_error: "not_connected" });
    return fail(409, "not_connected");
  }
  const providerId = (payload as { message_id?: string })?.message_id ?? null;
  if (!res?.ok || !providerId) {
    const code = metaSendCode(payload);
    await ctx.admin.rpc("wa_outbound_result", { p_id: clientId, p_provider: null, p_error: code });
    if (code === "token_expired") {
      await ctx.admin.from("channel_connections").update({ status: "broken", broken_reason: "token_expired" })
        .eq("id", connectionId);
    }
    return fail(code === "window_closed" ? 409 : 502, code);
  }
  await ctx.admin.rpc("wa_outbound_result", { p_id: clientId, p_provider: providerId, p_error: null });
  return json(200, { id: clientId, state: "sent" });
}

/** Messenger/Instagram attachments come as Meta CDN URLs; only those hosts are fetched. */
async function metaMedia(url: string, mime: string | null) {
  let host = "";
  try {
    host = new URL(url).hostname;
  } catch {
    return fail(410, "gone");
  }
  if (!/(^|\.)(fbcdn\.net|fbsbx\.com|cdninstagram\.com|facebook\.com)$/.test(host)) return fail(410, "gone");
  const file = await fetch(url);
  if (!file.ok || !file.body) return fail(410, "gone");
  return new Response(file.body, {
    status: 200,
    headers: {
      "content-type": file.headers.get("content-type") ?? mime ?? "application/octet-stream",
      "cache-control": "no-store",
    },
  });
}

/** The permission Meta names in a refusal ("(#200) Requires pages_messaging permission ..."), or null. */
function missingPermission(message: string | undefined): string | null {
  const m = /\b(pages_[a-z_]+|instagram_[a-z_]+|business_management|human_agent)\b/.exec(message ?? "");
  return m ? m[1] : null;
}

// "Connect Facebook & Instagram" (owner, settings.clinic). The Page token is the one the team stored in Vault
// (messenger_page_token:<org>:<page>), else one read with the stored system-user token. Subscribing the app to the
// Page is tried and a refusal is tolerated (the webhook may already be subscribed in the Meta dashboard); the Page
// name and its Instagram account are read when the token may, else left out. Connected = token + Page id recorded.
async function metaConnect(ctx: Ctx) {
  const org = String(ctx.body.org_id ?? "");
  if (!UUID.test(org)) return fail(400, "invalid_input");
  const member = await memberWith(ctx.caller, org, "settings.clinic");
  if (!member) return fail(403, "not_allowed");
  const { data } = await ctx.admin.rpc("ads_token_for", { p_org: org });
  const row = (Array.isArray(data) ? data[0] : null) as { token?: string; page_id?: string } | null;
  const typed = typeof ctx.body.page_id === "string" ? (ctx.body.page_id as string).trim() : "";
  const page = /^[0-9]{5,30}$/.test(typed) ? typed : (row?.page_id ?? "");
  if (!/^[0-9]{5,30}$/.test(page)) return fail(409, "no_page");

  const refuse = async (step: string, payload: unknown, status = 502) => {
    const msg = (payload as GraphError)?.error?.message;
    const permission = missingPermission(msg);
    const reason = `${step}:${permission ?? (payload as GraphError)?.error?.code ?? "failed"}`;
    await ctx.admin.rpc("meta_connect_save", { p_org: org, p_member: member, p_page: page, p_page_name: null,
      p_ig: null, p_ig_name: null, p_token: null, p_error: reason });
    return json(status, { code: "meta_refused", step, permission, message: (msg ?? "").slice(0, 300) });
  };

  let pageTok: string | null = null;
  const { data: stored } = await ctx.admin.rpc("meta_stored_page_token", { p_org: org, p_page: page });
  if (typeof stored === "string" && stored.length >= 20) pageTok = stored;
  if (!pageTok) {
    if (!row?.token) return fail(409, "ads_not_connected");
    const res = await fetch(`${GRAPH}/${page}?fields=access_token`, { headers: { Authorization: `Bearer ${row.token}` } });
    const body = await res.json().catch(() => ({})) as GraphError & { access_token?: string };
    if (!res.ok || !body.access_token) return await refuse("page_token", body);
    pageTok = body.access_token;
  }

  // Optional reads and the subscription: each refusal is tolerated.
  let name: string | null = null;
  let ig: { id?: string; username?: string } | undefined;
  const info = await fetch(`${GRAPH}/${page}?fields=name,instagram_business_account{id,username}`,
    { headers: { Authorization: `Bearer ${pageTok}` } }).catch(() => null);
  const pageInfo = info ? await info.json().catch(() => ({})) as { name?: string;
    instagram_business_account?: { id?: string; username?: string } } : {};
  if (info?.ok) {
    name = pageInfo.name ?? null;
    ig = pageInfo.instagram_business_account;
  } else {
    const plain = await fetch(`${GRAPH}/${page}?fields=name`, { headers: { Authorization: `Bearer ${pageTok}` } })
      .catch(() => null);
    if (plain?.ok) name = ((await plain.json().catch(() => ({}))) as { name?: string }).name ?? null;
  }
  const fields = "messages,messaging_postbacks,message_deliveries,message_reads,messaging_referrals";
  const sub = await fetch(`${GRAPH}/${page}/subscribed_apps?subscribed_fields=${fields}`, {
    method: "POST", headers: { Authorization: `Bearer ${pageTok}` },
  }).catch(() => null);
  const subBody = sub ? await sub.json().catch(() => ({})) as GraphError & { success?: boolean } : {};
  const subscribed = sub?.ok === true && (subBody as { success?: boolean }).success === true;
  // A refused subscription is reported back (and with the permission Meta named) but does not block.
  const subscribeRefused = subscribed ? null : missingPermission((subBody as GraphError)?.error?.message);

  const { data: saved, error } = await ctx.admin.rpc("meta_connect_save", {
    p_org: org, p_member: member, p_page: page, p_page_name: name, p_ig: ig?.id ?? null,
    p_ig_name: ig?.username ?? null, p_token: pageTok, p_error: null,
  });
  if (error) return fail(500, "server_error");
  return json(200, { page_id: page, page_name: name, instagram_id: ig?.id ?? null,
    instagram_username: ig?.username ?? null, subscribed, subscribe_permission: subscribeRefused,
    connections: saved ?? [] });
}
