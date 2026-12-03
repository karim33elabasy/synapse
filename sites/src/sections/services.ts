// `services`: chosen or all shown services, grouped by specialty if asked; prices only when allowed.

import type { Section, Service } from "../types.ts";
import type { Ctx } from "./common.ts";
import { chosen, dataHtml, dataTxt, digits, head } from "./common.ts";
import { escHtml } from "../escape.ts";
import { icon } from "../icons.ts";

export function formatPrice(n: number, currency: string | null | undefined, c: Ctx): string {
  const fixed = Number.isInteger(n) ? String(n) : n.toFixed(2);
  const [i, f] = fixed.split(".");
  const grouped = i.replace(/\B(?=(\d{3})+(?!\d))/g, ",");
  const num = f ? `${grouped}.${f}` : grouped;
  const cur = currency ? (c.ui.currency[currency] ?? currency) : "";
  return digits(c, cur ? `${num} ${cur}` : num);
}

function item(c: Ctx, sv: Service, prices: boolean): string {
  const name = dataHtml(c, sv.name);
  if (!name) return "";
  const p = prices && typeof sv.price === "number" && Number.isFinite(sv.price) && sv.price >= 0
    ? `<span class="price" dir="ltr">${escHtml(formatPrice(sv.price, c.data.currency, c))}</span>`
    : "";
  const ic = c.theme.style === "bold" ? icon("tooth") : icon("check");
  return `<li class="svc"><span class="svc-ic">${ic}</span><span class="svc-name">${name}</span>${p}</li>`;
}

export function services(s: Section, c: Ctx): string | null {
  const list = chosen(c.data.services, s.content.items);
  const prices = c.site.settings?.show_prices ?? c.data.show_prices ?? false;
  if (!list.length) return null;
  let body = "";
  if (s.content.group_by_specialty === true) {
    const groups = new Map<string, Service[]>();
    for (const sv of list) {
      const key = dataTxt(c, sv.specialty);
      if (!groups.has(key)) groups.set(key, []);
      groups.get(key)!.push(sv);
    }
    const keys = [...groups.keys()].sort((a, b) => (a === "" ? 1 : 0) - (b === "" ? 1 : 0));
    // One card per specialty, each with a compact list (reads well with many small groups).
    for (const k of keys) {
      const rows = groups.get(k)!.map((sv) => {
        const name = dataHtml(c, sv.name);
        if (!name) return "";
        const p = prices && typeof sv.price === "number" && Number.isFinite(sv.price) && sv.price >= 0
          ? `<span class="price" dir="ltr">${escHtml(formatPrice(sv.price, c.data.currency, c))}</span>`
          : "";
        return `<li><span class="svc-name">${name}</span>${p}</li>`;
      }).join("");
      if (!rows) continue;
      const label = k ? dataHtml(c, groups.get(k)![0].specialty) : escHtml(c.ui.other);
      body += `<li class="group card"><h3>${icon(c.theme.style === "bold" ? "tooth" : "plus", "ic")}<span>${label}</span></h3><ul class="rows">${rows}</ul></li>`;
    }
    if (body) body = `<ul class="grid groups">${body}</ul>`;
  } else {
    const items = list.map((sv) => item(c, sv, prices)).join("");
    if (items) body = `<ul class="grid svcs">${items}</ul>`;
  }
  if (!body) return null;
  return `<div class="wrap">${head(c, s, c.ui.servicesLabel)}${body}</div>`;
}
