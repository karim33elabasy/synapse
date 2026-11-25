// The WhatsApp number's health reading (specs/019 research R16), shared by platform-admin's nightly engine action
// `wa_health` and wa-send's `refresh_health` (one reader, two callers). It asks Meta for the phone number's quality,
// the business portfolio's messaging limit (`whatsapp_business_manager_messaging_limit`, with the deprecated
// `messaging_limit_tier` as fallback), throughput, status and name status. When Meta refuses a field as unknown
// (error 100), it asks once more without the portfolio field. Errors come back as { code } only; the token is never
// logged or returned.

export type FetchLike = (input: string, init?: RequestInit) => Promise<Response>;

export type HealthReading = {
  quality_raw: string | null;
  limit_tier: string | null;
  throughput: string | null;
  status: string | null;
  name_status: string | null;
  display_phone: string | null;
};

export type HealthResult = HealthReading | { code: string };

const BASE_FIELDS = ["quality_rating", "messaging_limit_tier", "throughput", "status", "name_status",
  "display_phone_number"];
const PORTFOLIO_FIELD = "whatsapp_business_manager_messaging_limit";

/** Meta's error code as one of our codes (190 / 102: the token no longer works). */
export function healthCode(payload: unknown, httpStatus: number): string {
  const code = (payload as { error?: { code?: number } })?.error?.code;
  if (code === 190 || code === 102) return "token_expired";
  if (code === 4 || code === 80007 || code === 130429) return "rate_limited";
  if (typeof code === "number") return `meta_${code}`;
  return `http_${httpStatus}`;
}

const text = (v: unknown, max: number): string | null => {
  if (typeof v === "string" && v.trim()) return v.trim().slice(0, max);
  if (typeof v === "number") return String(v).slice(0, max);
  return null;
};

// The portfolio limit may come as a plain tier text or as an object carrying it.
function limitOf(v: unknown): string | null {
  if (v && typeof v === "object") {
    const o = v as Record<string, unknown>;
    return text(o.tier ?? o.current_limit ?? o.limit ?? o.messaging_limit, 30);
  }
  return text(v, 30);
}

/** Reads one number's health. Never throws: a network failure is { code: "network" }. */
export async function readHealth(
  fetchFn: FetchLike,
  graphVersion: string,
  phoneNumberId: string,
  token: string,
): Promise<HealthResult> {
  if (!/^[0-9]{1,30}$/.test(phoneNumberId) || !token) return { code: "invalid_input" };
  const ask = async (fields: string[]) => {
    const url = `https://graph.facebook.com/${graphVersion}/${phoneNumberId}?fields=${fields.join(",")}`;
    const res = await fetchFn(url, {
      headers: { Authorization: `Bearer ${token}` },
      signal: AbortSignal.timeout(15_000),
    });
    const body = await res.json().catch(() => ({}));
    return { res, body: body as Record<string, unknown> };
  };
  try {
    let { res, body } = await ask([PORTFOLIO_FIELD, ...BASE_FIELDS]);
    if (!res.ok && (body as { error?: { code?: number } })?.error?.code === 100) {
      ({ res, body } = await ask(BASE_FIELDS));
    }
    if (!res.ok) return { code: healthCode(body, res.status) };
    const throughput = body.throughput as { level?: unknown } | string | undefined;
    return {
      quality_raw: text(body.quality_rating, 20),
      limit_tier: limitOf(body[PORTFOLIO_FIELD]) ?? text(body.messaging_limit_tier, 30),
      throughput: typeof throughput === "object" && throughput !== null ? text(throughput.level, 30) : text(throughput, 30),
      status: text(body.status, 30),
      name_status: text(body.name_status, 30),
      display_phone: text(body.display_phone_number, 40),
    };
  } catch {
    return { code: "network" };
  }
}
