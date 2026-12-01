// `whatsapp`: a button to the clinic's WhatsApp with a prefilled text ending in the page code (FR-026).

import type { Section } from "../types.ts";
import type { Ctx } from "./common.ts";
import { html, txt } from "./common.ts";
import { escAttr, escHtml, waUrl } from "../escape.ts";
import { icon } from "../icons.ts";

export function whatsapp(s: Section, c: Ctx): string | null {
  if (!c.whatsapp) return null;
  const pre = txt(c, s.content.text);
  const msg = [pre, c.pageCode ?? ""].filter(Boolean).join(" ");
  const url = waUrl(c.whatsapp, msg || undefined);
  if (!url) return null;
  const t = html(c, s.content.title);
  const label = txt(c, s.content.label) || c.ui.whatsapp;
  return `<div class="wrap band wa">${t ? `<h2>${t}</h2>` : ""}<div class="actions"><a class="btn btn-wa btn-lg" href="${
    escAttr(url)
  }" rel="noopener" target="_blank">${icon("whatsapp")}<span>${escHtml(label)}</span></a></div></div>`;
}
