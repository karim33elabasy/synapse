// `before_after` (phase 2, T040): pairs of pictures of the work. A pair is published only with a recorded consent
// (`site_consents`, checked when publishing: schema.ts consentGaps and SQL `_site_consent_gaps`); the page shows the two
// pictures and the caption, never the consent or anything about the person.

import type { Section } from "../types.ts";
import type { Ctx } from "./common.ts";
import { head, txt } from "./common.ts";
import { escAttr, escHtml, safeImage } from "../escape.ts";

export function beforeAfter(s: Section, c: Ctx): string | null {
  const pairs = Array.isArray(s.content.pairs) ? s.content.pairs as Record<string, unknown>[] : [];
  const img = (v: unknown, label: string) => {
    const src = safeImage(v);
    if (!src || !(src.startsWith("/media/") || src.startsWith("/_lib/samples/"))) return "";
    return `<figure><img src="${escAttr(src)}" alt="${escAttr(label)}" width="480" height="360" loading="lazy" decoding="async"><figcaption>${escHtml(label)}</figcaption></figure>`;
  };
  const rows = pairs.map((it) => {
    if (!it || typeof it !== "object" || typeof it.consent !== "string" || !it.consent) return "";
    const b = img(it.before, c.ui.before);
    const a = img(it.after, c.ui.after);
    if (!b || !a) return "";
    const cap = txt(c, it.caption);
    return `<li class="ba">${b}${a}${cap ? `<p class="ba-cap">${escHtml(cap)}</p>` : ""}</li>`;
  }).join("");
  if (!rows) return null;
  return `<div class="wrap">${head(c, s, "")}<ul class="bas">${rows}</ul></div>`;
}
