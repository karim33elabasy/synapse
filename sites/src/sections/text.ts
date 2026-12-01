// `text`: title and body.

import type { Section } from "../types.ts";
import type { Ctx } from "./common.ts";
import { html, paras } from "./common.ts";

export function text(s: Section, c: Ctx): string | null {
  const t = html(c, s.content.title);
  const b = paras(c, s.content.body);
  if (!t && !b) return null;
  return `<div class="wrap narrow">${t ? `<h2>${t}</h2>` : ""}${b ? `<div class="prose">${b}</div>` : ""}</div>`;
}
