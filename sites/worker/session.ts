// Editor session helpers (spec 024 US5, FR-014, SEC-020/021; T038). Pure functions over Web Crypto.
//
// The one-time link (`/_editor/?s=<64 hex>`) is exchanged by SQL (`site_editor_open`) for a session token that only
// ever lives in an HttpOnly, Secure, SameSite=Strict, host-only cookie (`__Host-` prefix: no Domain, Path=/). Every
// `/_admin/*` call made with the cookie also carries `x-csrf`, an HMAC of the session token under the Worker's secret,
// which the page gets in a `<meta>` and an attacker's page can neither read nor compute. Uploads use a second HMAC:
// a short-lived signed URL bound to the session, the file name, the type and the size.

export const COOKIE = "__Host-synapse_editor";
export const TOKEN = /^[0-9a-f]{64}$/;

const enc = new TextEncoder();

function b64url(buf: ArrayBuffer): string {
  let s = "";
  for (const x of new Uint8Array(buf)) s += String.fromCharCode(x);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function hmac(secret: string, purpose: string, msg: string): Promise<string> {
  const key = await crypto.subtle.importKey("raw", enc.encode(`${purpose}|${secret}`), { name: "HMAC", hash: "SHA-256" }, false, [
    "sign",
  ]);
  return b64url(await crypto.subtle.sign("HMAC", key, enc.encode(msg)));
}

/** Constant-time string compare. */
export function same(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let d = 0;
  for (let i = 0; i < a.length; i++) d |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return d === 0;
}

export function readCookie(header: string | null, name = COOKIE): string | null {
  if (!header || header.length > 8192) return null;
  for (const part of header.split(";")) {
    const i = part.indexOf("=");
    if (i < 0) continue;
    if (part.slice(0, i).trim() === name) {
      const v = part.slice(i + 1).trim();
      return TOKEN.test(v) ? v : null;
    }
  }
  return null;
}

export function sessionCookie(token: string, maxAge: number): string {
  return `${COOKIE}=${token}; Path=/; Max-Age=${Math.max(0, Math.min(maxAge, 14400))}; Secure; HttpOnly; SameSite=Strict`;
}

export const clearCookie = () => `${COOKIE}=; Path=/; Max-Age=0; Secure; HttpOnly; SameSite=Strict`;

export const csrfFor = (secret: string, session: string) => hmac(secret, "editor-csrf", session);

export async function csrfOk(secret: string, session: string, header: string | null): Promise<boolean> {
  return !!header && header.length < 100 && same(await csrfFor(secret, session), header);
}

/** Same-origin request (or no browser context at all): `Origin` absent or the site, `Sec-Fetch-Site` same-origin. */
export function sameSite(req: { headers: { get(n: string): string | null } }, host: string): boolean {
  const o = req.headers.get("origin");
  if (o !== null && o !== `https://${host}`) return false;
  const s = req.headers.get("sec-fetch-site");
  return s === null || s === "same-origin";
}

export interface UploadGrant {
  file: string;
  type: string;
  max: number;
  exp: number;
}

/** Signed upload URL query value, bound to the session (its hash), the site, the file name, type and size. */
export async function signUpload(secret: string, session: string, label: string, g: UploadGrant): Promise<string> {
  const body = `${g.file}.${g.type.replace("/", "_")}.${g.max}.${g.exp}`;
  return `${body}.${await hmac(secret, "editor-upload", `${label}|${session}|${body}`)}`;
}

export async function checkUpload(secret: string, session: string, label: string, t: string, now = Date.now()): Promise<UploadGrant | null> {
  const m = /^([0-9a-f]{32}(?:-(?:480|960|1600))?\.(?:webp|jpg|png))\.(image_(?:webp|jpeg|png))\.(\d{1,8})\.(\d{10,13})\.([A-Za-z0-9_-]{43})$/.exec(t);
  if (!m) return null;
  const body = `${m[1]}.${m[2]}.${m[3]}.${m[4]}`;
  if (!same(await hmac(secret, "editor-upload", `${label}|${session}|${body}`), m[5])) return null;
  const exp = Number(m[4]);
  if (exp < now) return null;
  return { file: m[1], type: m[2].replace("_", "/"), max: Number(m[3]), exp };
}
