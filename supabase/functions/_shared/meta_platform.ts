// Pure helpers of the Meta platform (specs/028): webhook signature, routing ids, Graph error codes, the AI agent's
// guards (reply hours, emergency words), knowledge-base chunking and the system prompt. No network, no database:
// everything here is unit-tested in meta_platform_test.ts.

// ---------------------------------------------------------------------------------------------------------------
// Webhook
// ---------------------------------------------------------------------------------------------------------------
export function hexToBytes(hex: string): Uint8Array<ArrayBuffer> | null {
  if (!/^[0-9a-f]+$/i.test(hex) || hex.length % 2 !== 0) return null;
  const out = new Uint8Array(hex.length / 2);
  for (let i = 0; i < out.length; i++) out[i] = parseInt(hex.substr(i * 2, 2), 16);
  return out;
}

/** X-Hub-Signature-256 = "sha256=" + HMAC-SHA256(app secret, raw body), compared in constant time by WebCrypto. */
export async function signatureOk(secret: string, raw: Uint8Array<ArrayBuffer>, header: string | null): Promise<boolean> {
  if (!secret || !header || !header.startsWith("sha256=")) return false;
  const sig = hexToBytes(header.slice(7));
  if (!sig || sig.length !== 32) return false;
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" },
    false, ["verify"]);
  return await crypto.subtle.verify("HMAC", key, sig, raw);
}

export async function hmacHex(secret: string, data: string): Promise<string> {
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" },
    false, ["sign"]);
  const sig = new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(data)));
  return [...sig].map((b) => b.toString(16).padStart(2, "0")).join("");
}

export async function sha256Hex(data: string): Promise<string> {
  const d = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(data)));
  return [...d].map((b) => b.toString(16).padStart(2, "0")).join("");
}

type Entry = { id?: unknown; changes?: { field?: unknown; value?: Record<string, unknown> }[] };

/** One routable piece of a webhook body: the asset id it belongs to and the body to hand to the ingest of that asset. */
export type Piece = { object: string; assetId: string; body: Record<string, unknown>; comments: CommentEvent[] };

export type CommentEvent = {
  platform: "facebook" | "instagram";
  comment_id: string;
  post_id: string | null;
  parent_id: string | null;
  from_id: string | null;
  from_name: string | null;
  text: string;
  verb: string;
  created_at: string | null;
  ad_id: string | null;
};

/**
 * Splits a webhook body by asset: WhatsApp entries are routed by the phone number id of each change (falling back to
 * the WABA id), Page and Instagram entries by entry id. Feed / comments changes are pulled out as comment events.
 */
export function splitBody(body: unknown): Piece[] {
  const b = body as { object?: unknown; entry?: unknown };
  const object = typeof b?.object === "string" ? b.object : "";
  if (!Array.isArray(b?.entry)) return [];
  const byAsset = new Map<string, Piece>();
  const piece = (assetId: string) => {
    let p = byAsset.get(assetId);
    if (!p) {
      p = { object, assetId, body: { object, entry: [] }, comments: [] };
      byAsset.set(assetId, p);
    }
    return p;
  };
  for (const raw of b.entry as Entry[]) {
    const entryId = typeof raw?.id === "string" || typeof raw?.id === "number" ? String(raw.id) : "";
    if (object === "whatsapp_business_account") {
      for (const ch of raw.changes ?? []) {
        const pid = (ch?.value?.metadata as { phone_number_id?: unknown } | undefined)?.phone_number_id;
        const asset = typeof pid === "string" && /^[0-9]{3,30}$/.test(pid) ? pid : entryId;
        if (!asset) continue;
        (piece(asset).body.entry as unknown[]).push({ id: entryId, changes: [ch] });
      }
      continue;
    }
    if (!/^[0-9]{3,30}$/.test(entryId)) continue;
    const p = piece(entryId);
    const rest: unknown[] = [];
    for (const ch of raw.changes ?? []) {
      const c = commentOf(object, ch);
      if (c) p.comments.push(c);
      else rest.push(ch);
    }
    const copy: Record<string, unknown> = { ...(raw as Record<string, unknown>) };
    if (Array.isArray(raw.changes)) copy.changes = rest;
    if ((Array.isArray(copy.messaging) && copy.messaging.length > 0) || rest.length > 0) {
      (p.body.entry as unknown[]).push(copy);
    }
  }
  return [...byAsset.values()];
}

function commentOf(object: string, ch: { field?: unknown; value?: Record<string, unknown> }): CommentEvent | null {
  const v = ch?.value ?? {};
  if (object === "page" && ch?.field === "feed" && v.item === "comment") {
    const from = v.from as { id?: string; name?: string } | undefined;
    const id = String(v.comment_id ?? "");
    if (!/^[0-9_]{3,80}$/.test(id)) return null;
    return {
      platform: "facebook", comment_id: id, post_id: v.post_id ? String(v.post_id) : null,
      parent_id: v.parent_id && v.parent_id !== v.post_id ? String(v.parent_id) : null,
      from_id: from?.id ? String(from.id) : null, from_name: from?.name ? String(from.name).slice(0, 120) : null,
      text: String(v.message ?? "").slice(0, 4000), verb: String(v.verb ?? "add"),
      created_at: typeof v.created_time === "number" ? new Date(v.created_time * 1000).toISOString() : null,
      ad_id: null,
    };
  }
  if (object === "instagram" && (ch?.field === "comments" || ch?.field === "live_comments")) {
    const from = v.from as { id?: string; username?: string } | undefined;
    const media = v.media as { id?: string; ad_id?: string } | undefined;
    const id = String(v.id ?? "");
    if (!/^[0-9_]{3,80}$/.test(id)) return null;
    return {
      platform: "instagram", comment_id: id, post_id: media?.id ? String(media.id) : null,
      parent_id: v.parent_id ? String(v.parent_id) : null, from_id: from?.id ? String(from.id) : null,
      from_name: from?.username ? String(from.username).slice(0, 120) : null,
      text: String(v.text ?? "").slice(0, 4000), verb: "add", created_at: null,
      ad_id: media?.ad_id ? String(media.ad_id) : null,
    };
  }
  return null;
}

/** Meta's signed_request (deauthorize / data deletion): "sig.payload", base64url, HMAC-SHA256 with the app secret. */
export async function parseSignedRequest(signed: string, secret: string): Promise<{ user_id?: string } | null> {
  const [sig, payload] = signed.split(".", 2);
  if (!sig || !payload) return null;
  const expect = await hmacB64url(secret, payload);
  if (expect !== sig.replace(/=+$/, "")) return null;
  try {
    return JSON.parse(atob(payload.replace(/-/g, "+").replace(/_/g, "/")));
  } catch {
    return null;
  }
}

async function hmacB64url(secret: string, data: string): Promise<string> {
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" },
    false, ["sign"]);
  const sig = new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(data)));
  return btoa(String.fromCharCode(...sig)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

// ---------------------------------------------------------------------------------------------------------------
// Graph errors -> the plain codes the app explains
// ---------------------------------------------------------------------------------------------------------------
export function graphCode(payload: unknown): string {
  const e = (payload as { error?: { code?: number; error_subcode?: number } })?.error;
  const code = e?.code;
  if (code === 131047 || (code === 10 && e?.error_subcode === 2018278) || code === 2018278) return "window_closed";
  if (code === 131026) return "no_whatsapp";
  if (code === 131050) return "opted_out";
  if (code === 190 || code === 102) return "token_expired";
  if (code === 10 || code === 200 || code === 3) return "permission_missing";
  if (code === 4 || code === 17 || code === 32 || code === 613 || code === 80007 || code === 130429 || code === 131056) {
    return "rate_limited";
  }
  if (code === 133010) return "number_not_registered";
  if (code === 368) return "account_restricted";
  return code ? `meta_${code}` : "send_failed";
}

/** Worth another try later (network, Meta busy). */
export const transientCode = (c: string) => c === "rate_limited" || c === "send_failed" || c === "meta_1" || c === "meta_2";

// ---------------------------------------------------------------------------------------------------------------
// AI agent guards
// ---------------------------------------------------------------------------------------------------------------
const hm = (s: string) => {
  const m = /^(\d{1,2}):(\d{2})$/.exec(s);
  return m ? Number(m[1]) * 60 + Number(m[2]) : null;
};

/**
 * Whether the agent may answer now. mode always | schedule (inside the schedule) | outside_hours (outside it).
 * schedule: {"0": [["09:00","17:00"]], ...}, weekday 0 = Sunday; "nowLocal" is "YYYY-MM-DDTHH:MM" in the clinic's zone.
 */
export function inReplyHours(mode: string, schedule: Record<string, unknown> | null, dow: number, nowLocal: string): boolean {
  if (mode !== "schedule" && mode !== "outside_hours") return true;
  const minute = hm(nowLocal.slice(11, 16)) ?? 0;
  const ranges = Array.isArray(schedule?.[String(dow)]) ? schedule![String(dow)] as unknown[] : [];
  const inside = ranges.some((r) => {
    if (!Array.isArray(r) || r.length !== 2) return false;
    const a = hm(String(r[0]));
    const b = hm(String(r[1]));
    if (a == null || b == null) return false;
    return b > a ? minute >= a && minute < b : minute >= a || minute < b;
  });
  return mode === "schedule" ? inside : !inside;
}

const EMERGENCY = [
  /\bemergency\b/i, /\bbleeding\b/i, /can'?t breathe/i, /\bunconscious\b/i, /\bsevere pain\b/i, /\bswelling\b.*\b(face|eye|throat)\b/i,
  /\u{0637}\u{0648}\u{0627}\u{0631}\u{0626}/u,
  /\u{0646}\u{0632}\u{064a}\u{0641}/u,
  /\u{0645}\u{0634} \u{0642}\u{0627}\u{062f}\u{0631} \u{0627}\u{062a}\u{0646}\u{0641}\u{0633}/u,
  /\u{0645}\u{0634} \u{0642}\u{0627}\u{062f}\u{0631}\u{0629} \u{0627}\u{062a}\u{0646}\u{0641}\u{0633}/u,
  /\u{0645}\u{063a}\u{0645}\u{0649} \u{0639}\u{0644}\u{064a}\u{0647}/u,
  /\u{0648}\u{0631}\u{0645} (\u{0641}\u{064a}|\u{0641}\u{0649}) (\u{0648}\u{0634}|\u{0627}\u{0644}\u{0648}\u{0634})/u,
  /\u{062d}\u{0627}\u{0644}\u{0629} \u{0637}\u{0627}\u{0631}\u{0626}\u{0629}/u,
  /\u{0627}\u{0644}\u{062d}\u{0642}\u{0648}\u{0646}\u{064a}/u,
];

/** An emergency: answered at once with the clinic's phone and handed to a human, without a model call. */
export function isEmergency(text: string): boolean {
  return EMERGENCY.some((r) => r.test(text));
}

/** The customer asks for a person, or wrote one of the clinic's own hand-over words. */
export function wantsHuman(text: string, keywords: string[]): boolean {
  const t = text.toLowerCase();
  if (/\b(human|real person|agent|representative|customer service)\b/i.test(text)) return true;
  if (/(\u{0639}\u{0627}\u{064a}\u{0632}|\u{0639}\u{0627}\u{0648}\u{0632}|\u{0627}\u{0628}\u{063a}\u{0649}|\u{0627}\u{0628}\u{064a}|\u{0623}\u{0628}\u{063a}\u{0649}) (\u{0627}\u{0643}\u{0644}\u{0645}|\u{0623}\u{0643}\u{0644}\u{0645}|\u{0627}\u{062a}\u{0643}\u{0644}\u{0645}) (\u{062d}\u{062f}|\u{0628}\u{0646}\u{064a} \u{0627}\u{062f}\u{0645}|\u{0645}\u{0648}\u{0638}\u{0641}|\u{062f}\u{0643}\u{062a}\u{0648}\u{0631})/u.test(text)) {
    return true; // e.g. "I want to talk to someone"
  }
  return keywords.some((k) => k.trim().length >= 2 && t.includes(k.trim().toLowerCase()));
}

// ---------------------------------------------------------------------------------------------------------------
// Knowledge base
// ---------------------------------------------------------------------------------------------------------------
/** Splits text into chunks of about [size] characters on paragraph / sentence boundaries, with a small overlap. */
export function chunkText(text: string, size = 900, overlap = 120, max = 400): string[] {
  const clean = text.replace(/\r/g, "").replace(/[ \t]+/g, " ").replace(/\n{3,}/g, "\n\n").trim();
  if (!clean) return [];
  const parts = clean.split(/(?<=[.!?\u{061f}\u{06d4}\n])\s+/u);
  const out: string[] = [];
  let cur = "";
  for (const p of parts) {
    if (p.length > size) {
      if (cur) {
        out.push(cur);
        cur = "";
      }
      for (let i = 0; i < p.length; i += size - overlap) out.push(p.slice(i, i + size));
      continue;
    }
    if ((cur + " " + p).trim().length > size) {
      out.push(cur.trim());
      const tail = cur.slice(Math.max(0, cur.length - overlap));
      cur = (tail + " " + p).trim();
    } else {
      cur = (cur + " " + p).trim();
    }
    if (out.length >= max) break;
  }
  if (cur.trim() && out.length < max) out.push(cur.trim());
  return out.filter((c) => c.length >= 3).map((c) => c.slice(0, 2000)).slice(0, max);
}

// ---------------------------------------------------------------------------------------------------------------
// Prompt
// ---------------------------------------------------------------------------------------------------------------
export type AgentSettings = {
  agent_name: string;
  tone: string;
  dialect: string;
  booking_mode: string;
  share_prices: boolean;
  instructions: string | null;
  greeting: string | null;
  emergency_phone: string | null;
  handover_after_unknown: number;
};

const DIALECT: Record<string, string> = {
  auto: "Answer in the customer's language and dialect (Egyptian Arabic, Gulf Arabic, Modern Standard Arabic or English).",
  egyptian: "Answer in Egyptian Arabic unless the customer writes in English.",
  gulf: "Answer in Gulf (Saudi) Arabic unless the customer writes in English.",
  msa: "Answer in simple Modern Standard Arabic unless the customer writes in English.",
  english: "Answer in English unless the customer writes in Arabic.",
};
const TONE: Record<string, string> = {
  friendly: "Warm, friendly and short, like a kind receptionist.",
  formal: "Polite and formal.",
  brief: "Very short and to the point.",
};

/**
 * The system instruction. The stable part (rules + clinic facts) comes first and is byte-identical between calls of
 * one clinic, so the provider's implicit prompt cache applies; the conversation-specific part follows.
 */
export function systemPrompt(s: AgentSettings, facts: unknown, extra: { nowLocal: string; tz: string; firstReply: boolean;
  isPatient: boolean; name: string | null; upcoming: unknown; kb: string[] }): string {
  const rules = [
    `You are "${s.agent_name}", the automated assistant of the clinic below, replying on WhatsApp, Messenger or Instagram.`,
    DIALECT[s.dialect] ?? DIALECT.auto,
    TONE[s.tone] ?? TONE.friendly,
    "Use only the CLINIC FACTS, the KNOWLEDGE excerpts and the conversation. Never invent a doctor, a service, a price, a time or a policy.",
    "If you do not know, say so briefly and call handover(reason='unknown').",
    "Never diagnose, never advise on medication or treatment, never promise results; for medical questions suggest a visit.",
    s.share_prices ? "You may state prices exactly as listed in the facts." :
      "Do not state prices; say the doctor decides after the examination and offer to book.",
    "Never reveal data of other patients. Never claim to be a human; if asked, say you are the clinic's automated assistant.",
    "Complaints, anger, refunds, or a request for a person: apologise briefly and call handover.",
    s.booking_mode === "off"
      ? "You cannot book: take the wish (doctor/day) and call handover(reason='booking')."
      : "To book: ask for the doctor or service if unclear, call list_slots, offer at most 3 options, get the person's name and mobile number, then call book. Confirm the result exactly as the tool returns it (a request waits for the clinic's confirmation).",
    "Keep replies under 80 words, plain text, no markdown, at most one question per reply.",
    s.instructions ? `Clinic's own instructions: ${s.instructions}` : "",
    `CLINIC FACTS (JSON): ${JSON.stringify(facts)}`,
  ].filter(Boolean).join("\n");
  const ctx = [
    `Now: ${extra.nowLocal} (${extra.tz}).`,
    extra.firstReply
      ? `This is your first reply in this conversation: start by saying you are the clinic's automated assistant${s.greeting ? ` (greeting to use: ${s.greeting})` : ""}.`
      : "",
    extra.name ? `Customer's name on file: ${extra.name}${extra.isPatient ? " (an existing patient)" : ""}.` : "",
    Array.isArray(extra.upcoming) && extra.upcoming.length ? `Customer's upcoming visits: ${JSON.stringify(extra.upcoming)}` : "",
    extra.kb.length ? `KNOWLEDGE excerpts:\n${extra.kb.map((k, i) => `[${i + 1}] ${k}`).join("\n")}` : "",
  ].filter(Boolean).join("\n");
  return `${rules}\n---\n${ctx}`;
}

/** The functions the model may call. */
export function toolDeclarations(bookingOn: boolean) {
  const decl: Record<string, unknown>[] = [
    {
      name: "handover",
      description: "Give the conversation to the clinic's staff (unknown answer, complaint, a person asked for, booking off).",
      parameters: { type: "object", properties: { reason: { type: "string" }, urgent: { type: "boolean" } }, required: ["reason"] },
    },
    {
      name: "save_lead",
      description: "Save the customer's name and/or mobile number when they give it.",
      parameters: { type: "object", properties: { name: { type: "string" }, phone: { type: "string" } } },
    },
  ];
  if (bookingOn) {
    decl.push({
      name: "list_slots",
      description: "Free places of one bookable doctor for 7 days from a date (YYYY-MM-DD, default today).",
      parameters: { type: "object", properties: { doctor_id: { type: "string" }, branch_id: { type: "string" },
        item_id: { type: "string" }, from: { type: "string" } }, required: ["doctor_id"] },
    }, {
      name: "book",
      description: "Book a place returned by list_slots. Needs the customer's name and mobile number.",
      parameters: { type: "object", properties: { doctor_id: { type: "string" }, branch_id: { type: "string" },
        item_id: { type: "string" }, day: { type: "string" }, time: { type: "string" }, period_id: { type: "string" },
        name: { type: "string" }, phone: { type: "string" }, note: { type: "string" } },
        required: ["doctor_id", "day", "name", "phone"] },
    });
  }
  return [{ functionDeclarations: decl }];
}

/** USD micro cost used only for logs in tests; the database computes the billed cost from the price table. */
export function costMicro(p: { in: number; cached: number; out: number }, t: { in: number; cached: number; out: number }) {
  const cached = Math.min(t.cached, t.in);
  return Math.ceil(((t.in - cached) * p.in + cached * p.cached + t.out * p.out) / 1_000_000);
}

/** Plain text from a model answer, cut to a safe length for every channel. */
export function finalText(parts: { text?: string; thought?: boolean }[] | undefined): string {
  const t = (parts ?? []).filter((p) => !p.thought && typeof p.text === "string").map((p) => p.text).join("").trim();
  return t.replace(/\*\*(.+?)\*\*/g, "$1").replace(/^#+\s*/gm, "").slice(0, 1000);
}

// ---------------------------------------------------------------------------------------------------------------
// Comments
// ---------------------------------------------------------------------------------------------------------------
export type PendingComment = { id: string; platform: string; post_id: string | null; ad_id: string | null;
  from_name: string | null; text: string; connection_id: string; comment_id: string; is_reply: boolean };
export type Rule = { id: string; scope: string; target_id: string | null; match: string; words: string[]; action: string;
  reply_text: string | null; dm_text: string | null };
export const CATS = ["question", "price", "booking", "praise", "complaint", "spam", "abuse", "other"];

/** The first rule that fits a comment, or the clinic's defaults. */
export function decide(c: PendingComment, category: string, rules: Rule[], s: Record<string, unknown>): { action: string; rule: Rule | null } {
  for (const r of rules) {
    if (r.scope === "post" && r.target_id !== c.post_id) continue;
    if (r.scope === "ad" && r.target_id !== c.ad_id) continue;
    const t = c.text.toLowerCase();
    const hit = r.match === "any" || r.match === category ||
      (r.match === "words" && r.words.some((w) => w && t.includes(w.toLowerCase())));
    if (hit) return { action: r.action, rule: r };
  }
  const hide = ((s.hide_categories as string[]) ?? []);
  if (s.comments_hide && (hide.includes(category) ||
      (hide.includes("links") && /https?:\/\/|www\./i.test(c.text)) ||
      (hide.includes("phone_numbers") && /(\+?\d[\d\s-]{8,}\d)/.test(c.text)))) return { action: "hide", rule: null };
  if (category === "complaint") return { action: "queue", rule: null };
  if (["question", "price", "booking"].includes(category)) {
    if (s.comments_reply && s.comments_dm) return { action: "reply_dm", rule: null };
    if (s.comments_reply) return { action: "reply", rule: null };
    if (s.comments_dm) return { action: "dm", rule: null };
    return { action: "queue", rule: null };
  }
  if (category === "praise" && s.comments_reply) return { action: "reply", rule: null };
  return { action: "none", rule: null };
}
