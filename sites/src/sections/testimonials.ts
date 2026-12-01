// `testimonials` (phase 2, T040): what patients said, with a first name or initials only. An item is shown only when
// the owner recorded that the person agreed (`consented: true`); the publish check refuses the page otherwise and
// names the item (schema.ts consentGaps), so this filter is a second guard, not the rule.

import type { Section } from "../types.ts";
import type { Ctx } from "./common.ts";
import { head, paras } from "./common.ts";
import { escHtml } from "../escape.ts";

export function testimonials(s: Section, c: Ctx): string | null {
  const items = Array.isArray(s.content.items) ? s.content.items as Record<string, unknown>[] : [];
  const rows = items.map((it) => {
    if (!it || typeof it !== "object" || it.consented !== true) return "";
    const body = paras(c, it.text);
    if (!body) return "";
    const name = typeof it.name === "string" ? it.name.trim().slice(0, 20) : "";
    return `<li><figure class="tst"><blockquote>${body}</blockquote>${name ? `<figcaption>${escHtml(name)}</figcaption>` : ""}</figure></li>`;
  }).join("");
  if (!rows) return null;
  return `<div class="wrap">${head(c, s, "")}<ul class="grid tsts">${rows}</ul></div>`;
}
