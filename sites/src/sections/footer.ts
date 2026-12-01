// `footer`: clinic name, small text, privacy link and "Report this page" (SEC-029).

import type { Section } from "../types.ts";
import type { Ctx } from "./common.ts";
import { dataHtml, paras } from "./common.ts";
import { escAttr, escHtml } from "../escape.ts";

export function footer(s: Section, c: Ctx): string {
  const name = dataHtml(c, c.data.clinic.name);
  const small = paras(c, s.content.text);
  const links: string[] = [];
  if (c.pages.some((p) => p.slug === "privacy") && c.page.slug !== "privacy") {
    links.push(`<a href="${escAttr(c.href("privacy"))}">${escHtml(c.ui.privacy)}</a>`);
  }
  links.push(`<a href="${escAttr(c.report)}" rel="nofollow noopener" target="_blank">${escHtml(c.ui.report)}</a>`);
  return `<div class="wrap foot-in"><div>${name ? `<p class="foot-name">${name}</p>` : ""}${
    small ? `<div class="foot-text">${small}</div>` : ""
  }</div><nav class="foot-links">${links.join("")}</nav></div>`;
}
