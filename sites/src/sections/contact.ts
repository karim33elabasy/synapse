// `contact`: call and directions buttons; left out when the clinic has neither phone nor address.

import type { Section } from "../types.ts";
import type { Ctx } from "./common.ts";
import { html } from "./common.ts";
import { button } from "./hero.ts";
import { mapUrl } from "./hours.ts";
import { escAttr, escHtml } from "../escape.ts";
import { icon } from "../icons.ts";

export function contact(s: Section, c: Ctx): string | null {
  const btns: string[] = [];
  if (s.content.call !== false) {
    const b = button(c, "call", "", "btn btn-p btn-lg");
    if (b) btns.push(b);
  }
  if (s.content.directions !== false) {
    const br = c.data.branches.find((b) => mapUrl(b, c));
    const url = br ? mapUrl(br, c) : null;
    if (url) {
      btns.push(`<a class="btn btn-o btn-lg" href="${escAttr(url)}" rel="noopener" target="_blank">${icon("pin")}<span>${
        escHtml(c.ui.directions)
      }</span></a>`);
    }
  }
  if (!btns.length) return null;
  const t = html(c, s.content.title);
  return `<div class="wrap band">${t ? `<h2>${t}</h2>` : ""}<div class="actions">${btns.join("")}</div></div>`;
}
