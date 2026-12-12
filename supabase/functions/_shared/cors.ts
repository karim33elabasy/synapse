// CORS for the web build (https://app.bondxtech.com), the platform console (https://bondxtech.com) and local dev. Desktop/mobile builds and server-to-server callers
// send no Origin and get exactly the responses they got before. An allowed Origin is reflected (never "*"), with
// Vary: Origin; a disallowed one gets no Access-Control headers. Preflight (OPTIONS) from an allowed Origin answers 204.

// The web app and the platform console (https://bondxtech.com/admincontrol; the origin is the apex, never the path).
const ALLOWED_ORIGINS = new Set(["https://app.bondxtech.com", "https://bondxtech.com"]);
const DEV_ORIGIN = /^http:\/\/(localhost|127\.0\.0\.1)(:\d{1,5})?$/;

export const ALLOW_HEADERS =
  "authorization, x-client-info, apikey, content-type, x-synapse-version, x-synapse-platform, x-synapse-source";

export type CorsOptions = {
  /** Also accept the opaque Origin `null` (a page opened from file://). Only for functions whose callers are bearer-token
   * staff consoles (platform-admin): no cookies are involved, so a `null` origin gains nothing. Off by default. */
  allowNull?: boolean;
};

export function allowedOrigin(origin: string | null, o: CorsOptions = {}): string | null {
  if (!origin) return null;
  if (origin === "null") return o.allowNull ? origin : null;
  return ALLOWED_ORIGINS.has(origin) || DEV_ORIGIN.test(origin) ? origin : null;
}

export function corsHeaders(origin: string | null, opts: CorsOptions = {}): Record<string, string> {
  const o = allowedOrigin(origin, opts);
  if (!o) return {};
  return {
    "Access-Control-Allow-Origin": o,
    "Vary": "Origin",
    "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
    "Access-Control-Allow-Headers": ALLOW_HEADERS,
    "Access-Control-Max-Age": "86400",
  };
}

/** Wraps a handler so every response (success, error, thrown) carries the CORS headers for an allowed Origin. */
export function withCors(
  handler: (req: Request) => Response | Promise<Response>,
  opts: CorsOptions = {},
): (req: Request) => Promise<Response> {
  return async (req: Request) => {
    const cors = corsHeaders(req.headers.get("origin"), opts);
    const allowed = Object.keys(cors).length > 0;
    if (allowed && req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });
    let res: Response;
    try {
      res = await handler(req);
    } catch (_) {
      res = new Response(JSON.stringify({ code: "server_error" }), {
        status: 500,
        headers: { "content-type": "application/json" },
      });
    }
    if (!allowed) return res;
    const headers = new Headers(res.headers);
    for (const [k, v] of Object.entries(cors)) headers.set(k, v);
    return new Response(res.body, { status: res.status, statusText: res.statusText, headers });
  };
}
