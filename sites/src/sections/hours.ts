// `hours`: branches with address, phone, opening hours and a map link.
// Empty blocks (no address, no phone, no hours, no map) are left out (FR-010b).

import type { Branch, Hours, Section } from "../types.ts";
import type { Ctx } from "./common.ts";
import { dataHtml, dataTxt, digits, head } from "./common.ts";
import { escAttr, escHtml, phoneShow, safeUrl, telUrl } from "../escape.ts";
import { icon } from "../icons.ts";

const TIME = /^([01]\d|2[0-3]):([0-5]\d)$/;
/** Week shown from Saturday (Egypt and the Gulf). */
const WEEK = [6, 0, 1, 2, 3, 4, 5];

export function formatTime(t: string, c: Ctx): string | null {
  const m = TIME.exec(t);
  if (!m) return null;
  const h = Number(m[1]);
  const h12 = h % 12 === 0 ? 12 : h % 12;
  return digits(c, `${h12}:${m[2]} ${h < 12 ? c.ui.am : c.ui.pm}`);
}

function rangeText(hours: Hours[], day: number, c: Ctx): string | null {
  const parts = hours.filter((h) => h.day === day)
    .map((h) => {
      const o = formatTime(h.open, c), cl = formatTime(h.close, c);
      return o && cl ? `${o} – ${cl}` : null;
    })
    .filter((x): x is string => !!x);
  return parts.length ? parts.join("، ") : null;
}

/**
 * One line for a closed `<details>` (fix round, critique P1-21): the longest run of days with the same hours and those
 * hours («السبت – الخميس · 12:00 م – 10:00 م»), so the summary says something before it is opened. "" without hours.
 */
export function hoursSummary(hours: Hours[] | undefined, c: Ctx): string {
  if (!hours || !hours.length) return "";
  const perDay = WEEK.map((d) => ({ d, r: rangeText(hours, d, c) }));
  const runs: { from: number; to: number; n: number; r: string }[] = [];
  for (const x of perDay) {
    const last = runs[runs.length - 1];
    if (x.r && last && last.r === x.r && WEEK.indexOf(last.to) === WEEK.indexOf(x.d) - 1) { last.to = x.d; last.n++; }
    else if (x.r) runs.push({ from: x.d, to: x.d, n: 1, r: x.r });
  }
  const best = runs.sort((a, b) => b.n - a.n)[0];
  if (!best) return "";
  const days = best.from === best.to ? c.ui.days[best.from] : `${c.ui.days[best.from]} – ${c.ui.days[best.to]}`;
  return `${days} · ${best.r}`;
}

export function hoursRows(hours: Hours[] | undefined, c: Ctx): string {
  if (!hours || !hours.length) return "";
  const perDay = WEEK.map((d) => ({ d, r: rangeText(hours, d, c) }));
  if (!perDay.some((x) => x.r)) return "";
  const rows: { from: number; to: number; r: string | null }[] = [];
  for (const x of perDay) {
    const last = rows[rows.length - 1];
    if (last && last.r === x.r) last.to = x.d;
    else rows.push({ from: x.d, to: x.d, r: x.r });
  }
  return `<dl class="hours">${
    rows.map((g) => {
      const days = g.from === g.to ? c.ui.days[g.from] : `${c.ui.days[g.from]} – ${c.ui.days[g.to]}`;
      return `<div${g.r ? "" : ' class="off"'}><dt>${escHtml(days)}</dt><dd>${escHtml(g.r ?? c.ui.closedDay)}</dd></div>`;
    }).join("")
  }</dl>`;
}

export function mapUrl(b: Branch, c: Ctx): string | null {
  const own = safeUrl(b.map_url);
  if (own && own.startsWith("https://")) return own;
  const addr = dataTxt(c, b.address);
  if (!addr) return null;
  const q = `${dataTxt(c, c.data.clinic.name)} ${addr}`.trim();
  return "https://www.google.com/maps/search/?api=1&query=" + encodeURIComponent(q);
}

function branchCard(b: Branch, c: Ctx, showMap: boolean): string {
  const name = dataHtml(c, b.name);
  const addr = dataHtml(c, b.address);
  const ph = phoneShow(b.phone);
  const tel = telUrl(b.phone);
  const rows = hoursRows(b.hours, c);
  const map = showMap ? mapUrl(b, c) : null;
  if (!addr && !ph && !rows && !map) return "";
  return `<article class="branch card">${name ? `<h3>${name}</h3>` : ""}${
    addr ? `<p class="line">${icon("pin")}<span>${addr}</span></p>` : ""
  }${ph && tel ? `<p class="line">${icon("phone")}<a href="${escAttr(tel)}" dir="ltr">${escHtml(ph)}</a></p>` : ""}${rows}${
    map ? `<a class="more" href="${escAttr(map)}" rel="noopener" target="_blank">${escHtml(c.ui.map)}${icon("arrow", "ic flip")}</a>` : ""
  }</article>`;
}

export function hours(s: Section, c: Ctx): string | null {
  const showMap = s.content.show_map_link !== false;
  const cards = c.data.branches.map((b) => branchCard(b, c, showMap)).filter(Boolean);
  if (!cards.length) return null;
  return `<div class="wrap">${head(c, s, c.ui.hours)}<div class="grid branches${cards.length === 1 ? " one" : ""}">${
    cards.join("")
  }</div></div>`;
}
