// Knowledge files of the website assistant ("Bo") on R2, written by platform-admin through the same short-lived token as
// the purge routes (purge.ts callerOk). Objects live under `platform/site-chat-knowledge/<id>/<file name>` in the
// synapse-sites bucket (owner rule: files on Cloudflare R2, never Supabase Storage). The Worker only stores and removes
// bytes under that one prefix; the extracted text and who may do what stay in the database.
//
//   POST https://static.<root>/_internal/kb/put?key=<key>      raw bytes, at most 5 MB; header x-content-type
//   POST https://static.<root>/_internal/kb/delete?key=<key>
import { callerOk, type PurgeEnv, type SitesPublic } from "./purge.ts";

export const KB_PREFIX = "platform/site-chat-knowledge/";
export const KB_MAX_BYTES = 5 * 1024 * 1024;
const U = "[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}";
export const KB_KEY = new RegExp(`^${KB_PREFIX}${U}/[A-Za-z0-9._-]{1,100}$`);
const TYPES = new Set(["application/pdf", "application/vnd.openxmlformats-officedocument.wordprocessingml.document", "text/plain", "text/markdown", "text/csv"]);

export interface KbEnv extends PurgeEnv {
  SITES: PurgeEnv["SITES"] & { put(key: string, value: Uint8Array, opts?: Record<string, unknown>): Promise<unknown> };
}

export async function kbRoute(req: Request, env: KbEnv, sp: SitesPublic, url: URL): Promise<Response> {
  const json = (status: number, body: unknown) =>
    new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json", "cache-control": "no-store", "X-Robots-Tag": "noindex" } });
  const path = url.pathname;
  if (req.method !== "POST" || (path !== "/_internal/kb/put" && path !== "/_internal/kb/delete")) return json(404, { code: "not_found" });
  if (!(await callerOk(req.headers.get("authorization"), env, sp))) return json(401, { code: "unauthorized" });
  const key = url.searchParams.get("key") ?? "";
  if (!KB_KEY.test(key)) return json(400, { code: "invalid_value" });
  try {
    if (path === "/_internal/kb/delete") {
      await env.SITES.delete(key);
      return json(200, { ok: true });
    }
    const type = (req.headers.get("x-content-type") ?? "").toLowerCase();
    if (!TYPES.has(type)) return json(400, { code: "invalid_value" });
    const len = Number(req.headers.get("content-length") ?? "0");
    if (len > KB_MAX_BYTES) return json(413, { code: "too_large" });
    const bytes = new Uint8Array(await req.arrayBuffer());
    if (bytes.length === 0) return json(400, { code: "invalid_value" });
    if (bytes.length > KB_MAX_BYTES) return json(413, { code: "too_large" });
    await env.SITES.put(key, bytes, { httpMetadata: { contentType: type } });
    return json(200, { ok: true, bytes: bytes.length });
  } catch (e) {
    console.error(JSON.stringify({ at: "kb", path, error: String((e as Error)?.message ?? e).slice(0, 200) }));
    return json(502, { code: "server_error" });
  }
}
