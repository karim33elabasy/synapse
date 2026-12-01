// `hero`: title, subtitle, one primary button; reads the clinic name and logo.

import type { Section } from "../types.ts";
import type { Ctx } from "./common.ts";
import { bookHref, dataHtml, dataTxt, html, paras, txt } from "./common.ts";
import { escAttr, escHtml, safeImage, waUrl } from "../escape.ts";
import { icon } from "../icons.ts";

export function button(c: Ctx, kind: string, label: string, cls: string): string {
  if (kind === "call" && c.tel) {
    return `<a class="${cls}" href="${escAttr(c.tel)}">${icon("phone")}<span>${escHtml(label || c.ui.call)}</span></a>`;
  }
  if (kind === "whatsapp" && c.whatsapp) {
    const url = waUrl(c.whatsapp, c.pageCode ?? undefined);
    if (url) {
      return `<a class="${cls} btn-wa" href="${escAttr(url)}" rel="noopener" target="_blank">${icon("whatsapp")}<span>${
        escHtml(label || c.ui.whatsapp)
      }</span></a>`;
    }
  }
  if (kind === "form") {
    const h = bookHref(c);
    if (h) return `<a class="${cls}" href="${escAttr(h)}">${icon("calendar")}<span>${escHtml(label || c.ui.book)}</span></a>`;
  }
  return "";
}

export function hero(s: Section, c: Ctx): string | null {
  const name = dataHtml(c, c.data.clinic.name);
  const title = html(c, s.content.title) || name;
  if (!title) return null;
  const sub = paras(c, s.content.subtitle);
  const kind = typeof s.content.button === "string" ? s.content.button : "form";
  const label = txt(c, s.content.button_label);
  // Primary button as chosen; fall back to the next available action so the hero is never without one.
  const order = [kind, ...["form", "call", "whatsapp"].filter((k) => k !== kind)];
  let primary = "";
  let used = "";
  for (const k of order) {
    primary = button(c, k, k === kind ? label : "", "btn btn-p btn-lg");
    if (primary) {
      used = k;
      break;
    }
  }
  const second = used !== "call" ? button(c, "call", "", "btn btn-o btn-lg") : button(c, "whatsapp", "", "btn btn-o btn-lg");
  const logo = safeImage(c.data.clinic.logo_url);
  const stats: string[] = [];
  const d = c.data;
  if (d.doctors.length) stats.push(`<li><b>${d.doctors.length}</b><span>${escHtml(c.ui.doctorsLabel)}</span></li>`);
  if (d.services.length) stats.push(`<li><b>${d.services.length}</b><span>${escHtml(c.ui.servicesLabel)}</span></li>`);
  if (d.branches.length > 1) stats.push(`<li><b>${d.branches.length}</b><span>${escHtml(c.ui.branchesLabel)}</span></li>`);
  const landing = c.theme.style === "landing";
  // An uploaded picture (editor, phase 2) takes the place of the logo card.
  const pic = safeImage(s.content.image);
  const card = pic
    ? `<div class="hero-media"><img src="${escAttr(pic)}" alt="" width="640" height="480" decoding="async"></div>`
    : !landing && (stats.length || logo)
    ? `<div class="hero-card">${logo ? `<img class="hero-logo" src="${escAttr(logo)}" alt="" width="96" height="96">` : ""}${
      stats.length ? `<ul class="stats">${stats.join("")}</ul>` : ""
    }</div>`
    : "";
  const plainName = dataTxt(c, c.data.clinic.name);
  const eyebrow = name && plainName && !txt(c, s.content.title).includes(plainName) ? `<p class="eyebrow">${name}</p>` : "";
  return `<div class="wrap hero-in${card ? " has-card" : ""}"><div class="hero-text">${eyebrow}<h1>${title}</h1>${
    sub ? `<div class="lead">${sub}</div>` : ""
  }${primary || second ? `<div class="actions">${primary}${second}</div>` : ""}</div>${card}</div>`;
}
