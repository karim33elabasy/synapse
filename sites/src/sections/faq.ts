// `faq`: up to 12 questions as native disclosure widgets (no script).

import type { Section } from "../types.ts";
import type { Ctx } from "./common.ts";
import { head, html, paras } from "./common.ts";

export function faq(s: Section, c: Ctx): string | null {
  const items = Array.isArray(s.content.items) ? s.content.items as Record<string, unknown>[] : [];
  const rows = items.map((it) => {
    const q = html(c, it.question);
    const a = paras(c, it.answer);
    return q && a ? `<details class="qa"><summary>${q}</summary><div class="ans">${a}</div></details>` : "";
  }).join("");
  if (!rows) return null;
  return `<div class="wrap narrow">${head(c, s, "")}<div class="faq">${rows}</div></div>`;
}
