// Links of builder v2 (buttons, rich text, cards, menus): one string per link, checked when saved and resolved when
// rendered. Allowed: `https://…` (safeUrl), `tel:`, `mailto:`, `/` or `/<slug>` (+ `#anchor`) for a page of this site,
// `#anchor` on the page, and the actions `@book` (the booking / form widget), `@call`, `@whatsapp`, `@map`.

import { safeUrl } from "./escape.ts";

export const LINK_MAX = 500;
export const ANCHOR = /^[a-z][a-z0-9-]{0,30}$/;
export const ACTIONS = ["@book", "@call", "@whatsapp", "@map"] as const;
const PAGE_LINK = /^\/(?:([a-z0-9-]{1,40})\/?)?(?:#([a-z][a-z0-9-]{0,30}))?$/;

export type LinkKind =
  | { kind: "url"; url: string }
  | { kind: "page"; slug: string; anchor: string | null }
  | { kind: "anchor"; anchor: string }
  | { kind: "action"; action: (typeof ACTIONS)[number] };

/** Parses a link; null when it is not allowed. */
export function parseLink(v: unknown): LinkKind | null {
  if (typeof v !== "string" || v.length === 0 || v.length > LINK_MAX) return null;
  const s = v.trim();
  if ((ACTIONS as readonly string[]).includes(s)) return { kind: "action", action: s as (typeof ACTIONS)[number] };
  if (s.startsWith("#")) return ANCHOR.test(s.slice(1)) ? { kind: "anchor", anchor: s.slice(1) } : null;
  if (s.startsWith("/")) {
    const m = PAGE_LINK.exec(s);
    return m ? { kind: "page", slug: m[1] ?? "", anchor: m[2] ?? null } : null;
  }
  const u = safeUrl(s);
  return u ? { kind: "url", url: u } : null;
}

export const isLink = (v: unknown) => parseLink(v) !== null;
