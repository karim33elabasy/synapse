// One escape function per output context (SEC-016). Every string that is not a
// fixed literal of this module goes through one of these before it reaches HTML.

// C0/C1 control characters (except tab and newline) and the bidi override /
// isolate controls that can be used to spoof text direction.
const CONTROL = /[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F-\u009F‪-‮⁦-⁩]/g;

const HAS_CONTROL = new RegExp(CONTROL.source);

const HTML_MAP: Record<string, string> = {
  "&": "&amp;",
  "<": "&lt;",
  ">": "&gt;",
  '"': "&quot;",
  "'": "&#39;",
  "`": "&#96;",
};

/** Removes control and bidi override characters. */
export function clean(s: string): string {
  return String(s).replace(CONTROL, "");
}

/** Text between tags. */
export function escHtml(s: unknown): string {
  return clean(s == null ? "" : String(s)).replace(/[&<>"'`]/g, (c) => HTML_MAP[c]);
}

/** Value of a double-quoted attribute. Also escapes newlines. */
export function escAttr(s: unknown): string {
  return escHtml(s).replace(/\n/g, "&#10;").replace(/\r/g, "&#13;").replace(/\t/g, "&#9;");
}

/** JSON put in a `data-*` attribute (never in an inline script). */
export function jsonAttr(v: unknown): string {
  const json = JSON.stringify(v)
    .replace(/</g, "\\u003c")
    .replace(/>/g, "\\u003e")
    .replace(/&/g, "\\u0026")
    .replace(/\u2028/g, "\\u2028")
    .replace(/\u2029/g, "\\u2029");
  return escAttr(json);
}

/** Plain text with blank-line paragraphs and line breaks → HTML. */
export function escParagraphs(s: string): string {
  return clean(s)
    .replace(/\r\n?/g, "\n")
    .split(/\n{2,}/)
    .map((p) => p.trim())
    .filter((p) => p.length > 0)
    .map((p) => "<p>" + escHtml(p).replace(/\n/g, "<br>") + "</p>")
    .join("");
}

// --- URLs -------------------------------------------------------------------

const HOST = /^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$/;
// Characters allowed in a path / query / fragment of a user link (already percent-encoded where needed).
const URL_REST = /^[A-Za-z0-9\-._~%!$&'()*+,;=:@/?#]*$/;

/**
 * A user or data link: `https:` (any public host), `tel:`, `mailto:` and
 * `https://wa.me/…`. Returns the normalised link, or `null` when refused.
 * `http:` is refused (contracts/section-schema.md: https only).
 */
export function safeUrl(input: unknown): string | null {
  if (typeof input !== "string") return null;
  const s = input.trim();
  if (s.length === 0 || s.length > 2000 || HAS_CONTROL.test(s) || /\s/.test(s)) return null;
  const lower = s.toLowerCase();
  if (lower.startsWith("tel:")) {
    const num = s.slice(4);
    return /^\+?[0-9][0-9\-.()]{2,30}$/.test(num) ? "tel:" + num.replace(/[^0-9+]/g, "") : null;
  }
  if (lower.startsWith("mailto:")) {
    const rest = s.slice(7);
    const [addr, query] = rest.split("?", 2);
    if (!/^[A-Za-z0-9._%+\-]{1,64}@[A-Za-z0-9.\-]{1,190}\.[A-Za-z]{2,24}$/.test(addr)) return null;
    if (query !== undefined && !/^[A-Za-z0-9\-._~%=&+]*$/.test(query)) return null;
    return "mailto:" + addr + (query ? "?" + query : "");
  }
  if (lower.startsWith("https://")) {
    const rest = s.slice(8);
    const cut = rest.search(/[/?#]/);
    const hostPort = (cut < 0 ? rest : rest.slice(0, cut)).toLowerCase();
    const tail = cut < 0 ? "" : rest.slice(cut);
    if (hostPort.includes("@")) return null; // no credentials
    const host = hostPort.replace(/:443$/, "");
    if (!HOST.test(host)) return null;
    if (!URL_REST.test(tail)) return null;
    return "https://" + host + tail;
  }
  return null;
}

/** A same-origin image path or an inline raster image; anything else → null. */
export function safeImage(input: unknown): string | null {
  if (typeof input !== "string") return null;
  const s = input.trim();
  if (/^\/(media|assets)\/[A-Za-z0-9._\-/]{1,200}\.(png|jpe?g|webp|avif)$/.test(s) && !s.includes("..")) return s;
  if (/^\/_lib\/samples\/[a-z0-9_]{2,40}\.webp$/.test(s)) return s;
  if (/^data:image\/(png|jpeg|webp);base64,[A-Za-z0-9+/]{1,200000}={0,2}$/.test(s)) return s;
  return null;
}

/** Digits of a phone in E.164 form (`+` and 7–15 digits), or null. */
export function e164(input: unknown): string | null {
  if (typeof input !== "string") return null;
  const s = input.replace(/[\s\-().]/g, "");
  return /^\+[1-9][0-9]{6,14}$/.test(s) ? s : null;
}

/** Local phone shown on the page: digits, `+` and spaces only. */
export function phoneText(input: unknown): string | null {
  if (typeof input !== "string") return null;
  const s = input.trim();
  if (!/^\+?[0-9][0-9 \-]{5,24}$/.test(s)) return null;
  return s;
}

/**
 * A phone as an Egyptian visitor reads it (fix round P1-20): +20 10 0123 4567 → «010 0123 4567», +20 2 3305 1122 →
 * «02 3305 1122», a hotline stays «19555»; other countries keep the international form. Display only: `tel:` and
 * WhatsApp links keep E.164.
 */
export function phoneShow(input: unknown): string | null {
  const p = phoneText(input);
  if (!p) return null;
  const d = p.replace(/[^0-9+]/g, "");
  const eg = d.startsWith("+20") ? "0" + d.slice(3) : d.startsWith("0020") ? "0" + d.slice(4) : /^0\d{8,10}$/.test(d) ? d : null;
  if (!eg) return p;
  if (/^01\d{9}$/.test(eg)) return `${eg.slice(0, 3)} ${eg.slice(3, 7)} ${eg.slice(7)}`;
  if (/^0[23]\d{8}$/.test(eg)) return `${eg.slice(0, 2)} ${eg.slice(2, 6)} ${eg.slice(6)}`;
  if (/^0\d{8,9}$/.test(eg)) return `${eg.slice(0, eg.length - 7)} ${eg.slice(-7, -4)} ${eg.slice(-4)}`;
  return p;
}

/** `tel:` link for a phone accepted by `phoneText`. */
export function telUrl(input: unknown): string | null {
  const p = phoneText(input);
  return p ? "tel:" + p.replace(/[^0-9+]/g, "") : null;
}

/** `https://wa.me/<digits>?text=…` for an E.164 number. */
export function waUrl(number: unknown, text?: string): string | null {
  const n = e164(number);
  if (!n) return null;
  const q = text ? "?text=" + encodeURIComponent(clean(text)) : "";
  return "https://wa.me/" + n.slice(1) + q;
}
