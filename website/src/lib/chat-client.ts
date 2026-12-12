// Client helper for the website chat widget: `sendChat` matches the widget's `onSend(text): Promise<string>` prop.
// Keeps an anonymous visitor id and the chat session id in localStorage (both optional: private mode just starts fresh).

const ENDPOINT =
  process.env.NEXT_PUBLIC_CHAT_ENDPOINT || "https://cusbnavrvygblecvqlcj.supabase.co/functions/v1/site-chat";
const VISITOR_KEY = "bondx.chat.visitor";
const SESSION_KEY = "bondx.chat.session";

import { SIM_STRINGS } from "@/content/sim-strings";

type ChatLocale = "en" | "ar";

export const CHAT_FALLBACK = SIM_STRINGS.en.chat.fallback;
/** The "cannot answer now" line in the page language. */
export const chatFallback = (locale: ChatLocale = "en") => SIM_STRINGS[locale].chat.fallback;

function store(key: string, value?: string): string | null {
  try {
    if (value !== undefined) window.localStorage.setItem(key, value);
    return window.localStorage.getItem(key);
  } catch {
    return null;
  }
}

let memoryVisitor: string | null = null;
function visitorId(): string {
  const saved = store(VISITOR_KEY);
  if (saved && /^[A-Za-z0-9_-]{8,64}$/.test(saved)) return saved;
  const bytes = new Uint8Array(16);
  crypto.getRandomValues(bytes);
  const id = memoryVisitor ?? Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
  memoryVisitor = id;
  store(VISITOR_KEY, id);
  return id;
}

/**
 * `pageLocale` is the language of the page the visitor is on. On Arabic pages it is sent as the `locale`
 * field (a field the endpoint already receives) so the answer can come back in Arabic; on English pages the
 * browser language is sent exactly as before.
 */
export async function sendChat(text: string, pageLocale: ChatLocale = "en"): Promise<string> {
  const CHAT_FALLBACK = chatFallback(pageLocale);
  try {
    const message = String(text ?? "").trim().slice(0, 1000);
    if (!message) return CHAT_FALLBACK;
    const ctrl = new AbortController();
    const timer = setTimeout(() => ctrl.abort(), 30_000);
    let res: Response;
    try {
      res = await fetch(ENDPOINT, {
        method: "POST",
        signal: ctrl.signal,
        headers: { "content-type": "application/json" },
        body: JSON.stringify({
          visitor_id: visitorId(),
          session_id: store(SESSION_KEY) || undefined,
          message,
          page_url: window.location.href.slice(0, 500),
          locale: pageLocale === "ar" ? "ar" : (navigator.language || "en").slice(0, 20),
        }),
      });
    } finally {
      clearTimeout(timer);
    }
    const data = (await res.json().catch(() => null)) as { session_id?: string | null; reply?: string } | null;
    if (data?.session_id) store(SESSION_KEY, data.session_id);
    // 429 and capped answers carry a friendly `reply` too; anything else without one falls back.
    if (typeof data?.reply === "string" && data.reply.trim()) return data.reply;
    return CHAT_FALLBACK;
  } catch {
    return CHAT_FALLBACK;
  }
}

/** Bo's switch and first line from the console (GET site-chat). null on any failure: the widget keeps its defaults. */
export async function fetchChatConfig(): Promise<{ enabled: boolean; greeting: string } | null> {
  try {
    const r = await fetch(ENDPOINT, { method: "GET" });
    if (!r.ok) return null;
    const j = (await r.json()) as { enabled?: unknown; greeting?: unknown };
    return {
      enabled: j.enabled !== false,
      greeting: typeof j.greeting === "string" ? j.greeting.trim().slice(0, 400) : "",
    };
  } catch {
    return null;
  }
}
