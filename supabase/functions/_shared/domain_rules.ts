// Custom domains of clinic sites (infra round): which host names a clinic may connect. Shared by the Edge Function
// `site-domain` (refuses before anything reaches Cloudflare) and the Worker `synapse-sites` (sites/worker/domains.ts:
// never maps a host that breaks these rules, whatever the database says). Pure, ASCII only.

/** The platform's own zone and the hosts nobody may claim (other platforms, local / reserved names). */
export const BLOCKED_SUFFIXES = [
  "bondxtech.com", "supabase.co", "supabase.in", "workers.dev", "pages.dev", "cloudflare.com", "cloudflare.net",
  "trycloudflare.com", "r2.dev", "localhost", "local", "internal", "invalid", "test", "example", "onion", "arpa", "lan",
  "home", "corp", "intranet",
];

/** Well-known names a clinic cannot own (a typo or an attack, never a clinic): the whole name or its registrable part. */
export const BLOCKED_NAMES = ["google.com", "facebook.com", "instagram.com", "whatsapp.com", "apple.com", "microsoft.com",
  "youtube.com", "tiktok.com", "x.com", "twitter.com", "meta.com", "amazon.com", "github.com", "gmail.com", "outlook.com"];

export type DomainRefusal = "invalid_domain" | "ip_address" | "platform_domain" | "blocked_domain" | "too_long";

/** A typed domain → its clean form (lower case, no scheme / path / port / trailing dot) or null when unreadable. */
export function cleanDomain(input: unknown): string | null {
  if (typeof input !== "string") return null;
  let h = input.trim().toLowerCase();
  h = h.replace(/^[a-z]+:\/\//, "").replace(/[/?#].*$/, "").replace(/:\d{1,5}$/, "").replace(/\.$/, "");
  return h || null;
}

/** Why a host cannot be connected, or null when it may be. */
export function domainRefusal(host: string): DomainRefusal | null {
  if (host.length > 253) return "too_long";
  if (/^\d{1,3}(\.\d{1,3}){3}$/.test(host) || host.includes(":") || /^\[/.test(host)) return "ip_address";
  const labels = host.split(".");
  if (labels.length < 2 || labels.length > 6) return "invalid_domain";
  for (const l of labels) {
    if (!/^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$/.test(l)) return "invalid_domain";
  }
  const tld = labels[labels.length - 1];
  if (!/^(?:[a-z]{2,24}|xn--[a-z0-9-]{2,59})$/.test(tld)) return "invalid_domain";
  if (BLOCKED_SUFFIXES.some((s) => host === s || host.endsWith("." + s))) {
    return host === "bondxtech.com" || host.endsWith(".bondxtech.com") ? "platform_domain" : "blocked_domain";
  }
  if (BLOCKED_NAMES.some((s) => host === s || host.endsWith("." + s))) return "blocked_domain";
  return null;
}

/** The partner of a host for the optional www <-> apex redirect: `www.x.com` <-> `x.com` (null when there is none). */
export function partnerHost(host: string): string | null {
  if (host.startsWith("www.")) {
    const apex = host.slice(4);
    return apex.split(".").length >= 2 ? apex : null;
  }
  return host.split(".").length === 2 ? "www." + host : null;
}
