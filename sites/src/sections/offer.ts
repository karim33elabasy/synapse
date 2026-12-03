// `offer`: title, body, note and an end date.

import type { Section } from "../types.ts";
import type { Ctx } from "./common.ts";
import { digits, html, paras } from "./common.ts";
import { button } from "./hero.ts";
import { escHtml } from "../escape.ts";
import { icon } from "../icons.ts";

/** `2026-12-31` → `31 December 2026` / `31 ديسمبر 2026` (no Intl: same bytes everywhere). */
export function formatDate(d: string, c: Ctx): string | null {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(d);
  if (!m) return null;
  const month = c.ui.months[Number(m[2]) - 1];
  return month ? digits(c, `${Number(m[3])} ${month} ${m[1]}`) : null;
}

export function offer(s: Section, c: Ctx): string | null {
  const t = html(c, s.content.title);
  const b = paras(c, s.content.body);
  if (!t && !b) return null;
  const note = html(c, s.content.note);
  const until = typeof s.content.until === "string" ? formatDate(s.content.until, c) : null;
  const cta = button(c, "form", "", "btn btn-p btn-lg") || button(c, "whatsapp", "", "btn btn-p btn-lg") ||
    button(c, "call", "", "btn btn-p btn-lg");
  return `<div class="wrap"><div class="offer">${
    until ? `<p class="badge">${icon("star")}<span>${escHtml(c.ui.until)} ${escHtml(until)}</span></p>` : ""
  }${t ? `<h2>${t}</h2>` : ""}${b ? `<div class="offer-body">${b}</div>` : ""}${note ? `<p class="note">${note}</p>` : ""}${
    cta ? `<div class="actions">${cta}</div>` : ""
  }</div></div>`;
}
